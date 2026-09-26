#pragma once

#if defined(__APPLE__)
namespace haptics
{
	void Init();
	void Shutdown();

	bool IsEnabled();
	void SetEnabled(bool enable);

	void Flipper();
	void Plunger();
	void Nudge();
	void BallBounce(float intensity = 0.5f);
}
#else
namespace haptics
{
	inline void Init() {}
	inline void Shutdown() {}

	inline bool IsEnabled() { return false; }
	inline void SetEnabled(bool) {}

	inline void Flipper() {}
	inline void Plunger() {}
	inline void Nudge() {}
	inline void BallBounce(float = 0.5f) {}
}
#endif
