#include "stove_client.h"

#include "base_guard.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace {

// 게임이 스토브 앱에서 켜졌는지 확인하는 시간. 스토브 예제와 같은 값이다.
constexpr uint32_t LAUNCH_WAIT_MILLISECONDS = 60000;
constexpr uint32_t VERSION_LENGTH = 64;

// SDK 의 글자는 비어 있으면 nullptr 일 수 있다.
String sdk_text(const wchar_t *p_text) {
	return p_text == nullptr ? String() : String(p_text);
}

} // namespace

StoveClient::~StoveClient() {
	stop();
}

void StoveClient::start(const String &p_environment, const String &p_game_id, const String &p_app_key, bool p_open_launcher) {
	ERR_FAIL_COND_MSG(state != STATE_IDLE, "StoveClient is already started.");
	error = String();
	game_id = p_game_id;
	auto param = StoveMakeParam<IStoveRestartAppIfNecessaryParam>();
	if (!param.IsValid()) {
		state = STATE_FAILED;
		error = "Stove_CreateParam";
		return;
	}
	param->SetEnvironment(p_environment.wide_string().get_data());
	param->SetGameId(p_game_id.wide_string().get_data());
	param->SetAppKey(p_app_key.wide_string().get_data());
	param->SetWaitTimeMilliSec(LAUNCH_WAIT_MILLISECONDS);
	param->SetLaunchStoveLauncher(p_open_launcher);
	state = STATE_CHECKING;
	Stove_RestartAppIfNecessary(param.Get(), launch_checked, this);
}

void StoveClient::poll() {
	// 끝낸 뒤에는 SDK 함수를 부르면 안 된다. READY 뒤에도 규제 알림이 오므로 계속 부른다.
	if (state == STATE_CHECKING || initialized) {
		Stove_RunCallback();
	}
}

void StoveClient::stop() {
	if (initialized) {
		initialized = false;
		// 플레이 시간을 보내느라 최대 3초 걸릴 수 있다(SDK 3.5.3).
		StoveResultGuard result(Stove_Uninitialize());
	}
	state = STATE_IDLE;
}

String StoveClient::get_sdk_version() const {
	wchar_t version[VERSION_LENGTH] = {};
	StoveResultGuard result(Stove_GetVersion(version, VERSION_LENGTH));
	return result ? String(version) : String();
}

String StoveClient::get_user_id() const {
	if (state != STATE_READY) {
		return String();
	}
	StoveGuard<IStoveUser> user;
	StoveResultGuard result(Stove_GetUser(user.Put()));
	if (!result || user->GetUserId() == 0) {
		return String();
	}
	return String::num_uint64(user->GetUserId());
}

void StoveClient::fail(const String &p_step, const IStoveCallbackResult *p_result) {
	state = STATE_FAILED;
	error = p_step + String(" code=") + String::num_int64(p_result->GetResult()->GetResultCode()) + String(" ") + sdk_text(p_result->GetErrorMessage());
}

void StoveClient::on_launch_checked(const IStoveCallbackResult *p_result, const IStoveRestartAppIfNecessaryOutcome *p_outcome) {
	if (!p_result->GetResult()->IsSuccessful()) {
		fail("Stove_RestartAppIfNecessary", p_result);
		return;
	}
	if (p_outcome->IsRestartRequired()) {
		state = STATE_RESTARTING;
		return;
	}
	// 게임 안 결제를 쓰지 않으므로 설정 없이 켠다. 환경 · 게임 번호 · 키는 앞 단계의 값을 SDK 가 이어 쓴다.
	StoveResultGuard result(Stove_Initialize(nullptr));
	if (!result) {
		// 일부만 켜졌을 수 있어 정리하고 끝낸다(SDK 문서).
		StoveResultGuard cleanup(Stove_Uninitialize());
		state = STATE_FAILED;
		error = String("Stove_Initialize code=") + String::num_int64(result.GetResultCode());
		return;
	}
	initialized = true;
	// 국내 서비스에 꼭 있어야 하는 알림(게임시간 선택제 · 과몰입 방지). 한 번만 등록한다.
	Stove_ShutdownNotification(nullptr, shutdown_notified, this);
	Stove_OverImmersionNotification(nullptr, over_immersion_notified, this);
	Stove_FetchOwnerships(nullptr, ownerships_fetched, this);
}

void StoveClient::on_ownerships(const IStoveCallbackResult *p_result, const IStoveOwnershipList *p_list) {
	if (!p_result->GetResult()->IsSuccessful()) {
		fail("Stove_FetchOwnerships", p_result);
		return;
	}
	state = STATE_NOT_OWNED;
	for (uint32_t i = 0; i < p_list->GetCount(); i++) {
		const IStoveOwnership *item = p_list->GetAt(i);
		// 환불한 게임은 Lose 로 온다 → Acquire 만 산 것으로 친다.
		if (item != nullptr && item->GetOwnershipCode() == k_EStoveOwnershipCode_Acquire && item->GetGameCode() == k_EStoveOwnershipGameCode_Basic && sdk_text(item->GetGameId()) == game_id) {
			state = STATE_READY;
			return;
		}
	}
}

StoveClient *StoveClient::self(const IStoveCallbackResult *p_result) {
	return static_cast<StoveClient *>(p_result->GetUserData());
}

void __cdecl StoveClient::launch_checked(const IStoveCallbackResult *p_result, const IStoveRestartAppIfNecessaryOutcome *p_outcome) {
	self(p_result)->on_launch_checked(p_result, p_outcome);
}

void __cdecl StoveClient::ownerships_fetched(const IStoveCallbackResult *p_result, const IStoveOwnershipList *p_list) {
	self(p_result)->on_ownerships(p_result, p_list);
}

// 대상이 아닌 계정이나 다른 나라에서는 실패로 온다. 정상이므로 조용히 넘긴다.
void __cdecl StoveClient::shutdown_notified(const IStoveCallbackResult *p_result, const IStoveShutdownInfo *p_info) {
	if (p_result->GetResult()->IsSuccessful()) {
		self(p_result)->emit_signal("notice_received", sdk_text(p_info->GetMsg()), p_info->GetExposureTime(), p_info->GetInadvanceMinutes() <= 0);
	}
}

void __cdecl StoveClient::over_immersion_notified(const IStoveCallbackResult *p_result, const IStoveOverImmersionInfo *p_info) {
	if (p_result->GetResult()->IsSuccessful()) {
		self(p_result)->emit_signal("notice_received", sdk_text(p_info->GetMsg()), p_info->GetExposureTime(), false);
	}
}

void StoveClient::_bind_methods() {
	ClassDB::bind_method(D_METHOD("start", "environment", "game_id", "app_key", "open_launcher"), &StoveClient::start);
	ClassDB::bind_method(D_METHOD("poll"), &StoveClient::poll);
	ClassDB::bind_method(D_METHOD("stop"), &StoveClient::stop);
	ClassDB::bind_method(D_METHOD("get_state"), &StoveClient::get_state);
	ClassDB::bind_method(D_METHOD("get_error"), &StoveClient::get_error);
	ClassDB::bind_method(D_METHOD("get_sdk_version"), &StoveClient::get_sdk_version);
	ClassDB::bind_method(D_METHOD("get_user_id"), &StoveClient::get_user_id);

	// must_quit = 게임시간 선택제의 시간이 끝났다. 글은 고치지 말고 그대로 보여 준다(SDK 문서).
	ADD_SIGNAL(MethodInfo("notice_received", PropertyInfo(Variant::STRING, "message"), PropertyInfo(Variant::INT, "seconds"), PropertyInfo(Variant::BOOL, "must_quit")));

	BIND_ENUM_CONSTANT(STATE_IDLE);
	BIND_ENUM_CONSTANT(STATE_CHECKING);
	BIND_ENUM_CONSTANT(STATE_READY);
	BIND_ENUM_CONSTANT(STATE_RESTARTING);
	BIND_ENUM_CONSTANT(STATE_NOT_OWNED);
	BIND_ENUM_CONSTANT(STATE_FAILED);
}
