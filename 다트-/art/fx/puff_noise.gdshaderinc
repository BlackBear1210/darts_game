// 연기 덩어리와 물감 줄기의 자리를 정하는 무작위 값(puff_smoke · paint_splat 이 함께 쓴다).
float hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 hash33(vec3 p) {
	return vec3(hash3(p), hash3(p + 17.31), hash3(p + 41.77));
}
