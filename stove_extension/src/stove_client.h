#pragma once
// 스토브 PC SDK 를 GDScript 에서 부를 수 있게 잇는 클래스. 게임 규칙이나 화면은 여기에 넣지 않는다.
// 순서: start() → 매 프레임 poll() → get_state() 가 READY 면 산 사람 → 끌 때 stop().

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/string.hpp>

#include "stove_api.h"

class StoveClient : public godot::RefCounted {
	GDCLASS(StoveClient, godot::RefCounted)

public:
	enum State {
		STATE_IDLE, // 아직 시작하지 않았거나 끝냈다.
		STATE_CHECKING, // 스토브의 대답을 기다린다.
		STATE_READY, // 이 계정이 게임을 가지고 있다.
		STATE_RESTARTING, // 스토브 앱이 게임을 다시 켠다. 지금 켜진 게임은 바로 꺼야 한다.
		STATE_NOT_OWNED, // 확인은 됐지만 이 계정에 게임이 없다.
		STATE_FAILED, // 확인하지 못했다. 까닭은 get_error().
	};

	~StoveClient();

	void start(const godot::String &p_environment, const godot::String &p_game_id, const godot::String &p_app_key, bool p_open_launcher);
	void poll();
	void stop();
	State get_state() const { return state; }
	godot::String get_error() const { return error; }
	godot::String get_sdk_version() const;
	// 로그인한 계정의 번호(GameUserId). READY 일 때만 있고, 읽지 못하면 빈 글자.
	godot::String get_user_id() const;

protected:
	static void _bind_methods();

private:
	State state = STATE_IDLE;
	godot::String error;
	godot::String game_id;
	// SDK 를 켰으면 true. 켜지 않았을 때 Stove_Uninitialize 를 부르면 안 된다.
	bool initialized = false;

	void fail(const godot::String &p_step, const IStoveCallbackResult *p_result);
	void on_launch_checked(const IStoveCallbackResult *p_result, const IStoveRestartAppIfNecessaryOutcome *p_outcome);
	void on_ownerships(const IStoveCallbackResult *p_result, const IStoveOwnershipList *p_list);

	// SDK 가 부르는 함수. poll() 안에서, poll() 을 부른 스레드에서만 불린다.
	static StoveClient *self(const IStoveCallbackResult *p_result);
	static void __cdecl launch_checked(const IStoveCallbackResult *p_result, const IStoveRestartAppIfNecessaryOutcome *p_outcome);
	static void __cdecl ownerships_fetched(const IStoveCallbackResult *p_result, const IStoveOwnershipList *p_list);
	static void __cdecl shutdown_notified(const IStoveCallbackResult *p_result, const IStoveShutdownInfo *p_info);
	static void __cdecl over_immersion_notified(const IStoveCallbackResult *p_result, const IStoveOverImmersionInfo *p_info);
};

VARIANT_ENUM_CAST(StoveClient::State);
