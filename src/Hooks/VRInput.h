#pragma once

namespace CSFVR
{
	class VRInputSink : public RE::BSTEventSink<RE::InputEvent*>
	{
	public:
		static VRInputSink& GetSingleton()
		{
			static VRInputSink instance;
			return instance;
		}

		static void Install();

		RE::BSEventNotifyControl ProcessEvent(
			RE::InputEvent* const* a_event,
			RE::BSTEventSource<RE::InputEvent*>* a_source) override;

	private:
		VRInputSink() = default;

		static constexpr float kThumbstickDeadzone = 0.25f;
		static constexpr float kInitialDelaySeconds = 0.40f;
		static constexpr float kRepeatSeconds = 0.30f;

		float _lastFireTime{ 0.0f };
		float _holdStartTime{ 0.0f };
		bool _thumbstickActive{ false };
		bool _initialFired{ false };
	};
}

