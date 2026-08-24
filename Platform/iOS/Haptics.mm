#include "Haptics.h"

#include <TargetConditionals.h>

#if TARGET_OS_IPHONE || TARGET_OS_SIMULATOR || TARGET_OS_IOS
#import <UIKit/UIKit.h>
#include <algorithm>
#include "SDL.h"

namespace
{
	bool s_enabled = true;
	UIImpactFeedbackGenerator* s_flipperGen = nil;
	UIImpactFeedbackGenerator* s_plungerGen = nil;
	UIImpactFeedbackGenerator* s_nudgeGen = nil;
	UIImpactFeedbackGenerator* s_bounceGen = nil;
}

namespace haptics
{
	void Init()
	{
		if (@available(iOS 13.0, *))
		{
			if (!s_bounceGen)
			{
				s_bounceGen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleSoft];
				[s_bounceGen prepare];
			}
		}
		if (@available(iOS 10.0, *))
		{
			if (!s_flipperGen)
			{
				s_flipperGen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
				[s_flipperGen prepare];
			}
			if (!s_plungerGen)
			{
				s_plungerGen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
				[s_plungerGen prepare];
			}
			if (!s_nudgeGen)
			{
				s_nudgeGen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
				[s_nudgeGen prepare];
			}
			if (!s_bounceGen)
			{
				s_bounceGen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
				[s_bounceGen prepare];
			}
		}
	}

	void Shutdown()
	{
		s_flipperGen = nil;
		s_plungerGen = nil;
		s_nudgeGen = nil;
		s_bounceGen = nil;
	}

	bool IsEnabled()
	{
		return s_enabled;
	}

	void SetEnabled(bool enable)
	{
		s_enabled = enable;
	}

	void Flipper()
	{
		if (!s_enabled)
			return;

		if (@available(iOS 10.0, *))
		{
			if (s_flipperGen)
			{
				[s_flipperGen impactOccurred];
				[s_flipperGen prepare];
			}
		}
	}

	void Plunger()
	{
		if (!s_enabled)
			return;

		if (@available(iOS 10.0, *))
		{
			if (s_plungerGen)
			{
				[s_plungerGen impactOccurred];
				[s_plungerGen prepare];
			}
		}
	}

	void Nudge()
	{
		if (!s_enabled)
			return;

		if (@available(iOS 10.0, *))
		{
			if (s_nudgeGen)
			{
				[s_nudgeGen impactOccurred];
				[s_nudgeGen prepare];
			}
		}
	}

	void BallBounce(float intensity)
	{
		if (!s_enabled)
			return;

		static uint32_t lastBounceTime = 0;
		uint32_t now = SDL_GetTicks();
		if (now - lastBounceTime < 45)
			return;
		lastBounceTime = now;

		if (@available(iOS 13.0, *))
		{
			if (s_bounceGen)
			{
				float clampedIntensity = std::max(0.2f, std::min(intensity, 0.7f));
				[s_bounceGen impactOccurredWithIntensity:clampedIntensity];
				[s_bounceGen prepare];
			}
		}
		else if (@available(iOS 10.0, *))
		{
			if (s_bounceGen)
			{
				[s_bounceGen impactOccurred];
				[s_bounceGen prepare];
			}
		}
	}
}

#else

namespace
{
	bool s_enabled = false;
}

namespace haptics
{
	void Init() {}
	void Shutdown() {}
	bool IsEnabled() { return s_enabled; }
	void SetEnabled(bool enable) { s_enabled = enable; }
	void Flipper() {}
	void Plunger() {}
	void Nudge() {}
	void BallBounce(float) {}
}

#endif
