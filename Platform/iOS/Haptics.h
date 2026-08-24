#pragma once

namespace haptics
{
	void Init();
	void Shutdown();

	bool IsEnabled();
	void SetEnabled(bool enable);

	void Flipper();
	void Plunger();
	void Nudge();
}
