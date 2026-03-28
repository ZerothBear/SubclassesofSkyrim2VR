#include "Hooks/VRInput.h"

#include <cmath>

namespace CSFVR
{
	void VRInputSink::Install()
	{
		auto* inputManager = RE::BSInputDeviceManager::GetSingleton();
		if (!inputManager) {
			spdlog::error("VRInputSink: BSInputDeviceManager not available");
			return;
		}

		inputManager->AddEventSink(&GetSingleton());
		spdlog::info("VRInputSink: registered for InputEvent on BSInputDeviceManager");
	}

	RE::BSEventNotifyControl VRInputSink::ProcessEvent(
		RE::InputEvent* const* a_event,
		RE::BSTEventSource<RE::InputEvent*>*)
	{
		if (!a_event) {
			return RE::BSEventNotifyControl::kContinue;
		}

		auto* eventSource = SKSE::GetModCallbackEventSource();
		if (!eventSource) {
			return RE::BSEventNotifyControl::kContinue;
		}

		static float sAccumTime = 0.0f;
		sAccumTime += RE::BSTimer::GetSingleton()->realTimeDelta;

		for (auto* event = *a_event; event; event = event->next) {
			if (event->GetEventType() != RE::INPUT_EVENT_TYPE::kThumbstick) {
				continue;
			}

			auto* thumbstick = event->AsThumbstickEvent();
			if (!thumbstick) {
				continue;
			}

			// Use left thumbstick in VR for menu/node navigation input.
			if (!thumbstick->IsLeft()) {
				continue;
			}

			const float x = thumbstick->xValue;
			const float y = thumbstick->yValue;

			const bool pastDeadzone =
				(y > kThumbstickDeadzone) || (y < -kThumbstickDeadzone) ||
				(x > kThumbstickDeadzone) || (x < -kThumbstickDeadzone);

			if (!pastDeadzone) {
				if (_thumbstickActive) {
					_thumbstickActive = false;
					_initialFired = false;
				}
				continue;
			}

			bool shouldFire = false;
			if (!_thumbstickActive) {
				_thumbstickActive = true;
				_initialFired = true;
				_holdStartTime = sAccumTime;
				_lastFireTime = sAccumTime;
				shouldFire = true;
			} else if (_initialFired) {
				const float holdDuration = sAccumTime - _holdStartTime;
				if (holdDuration >= kInitialDelaySeconds) {
					const float sinceLast = sAccumTime - _lastFireTime;
					if (sinceLast >= kRepeatSeconds) {
						_lastFireTime = sAccumTime;
						shouldFire = true;
					}
				}
			}

			if (!shouldFire) {
				continue;
			}

			const char* eventName = nullptr;
			if (std::abs(y) >= std::abs(x)) {
				eventName = (y > 0.0f) ? "CSFVR_ThumbUp" : "CSFVR_ThumbDown";
			} else {
				eventName = (x > 0.0f) ? "CSFVR_ThumbRight" : "CSFVR_ThumbLeft";
			}

			spdlog::info("VRInputSink: {} (x={:.2f} y={:.2f})", eventName, x, y);

			SKSE::ModCallbackEvent modEvent{
				RE::BSFixedString(eventName),
				RE::BSFixedString(""),
				0.0f,
				nullptr
			};
			eventSource->SendEvent(&modEvent);
		}

		return RE::BSEventNotifyControl::kContinue;
	}
}

