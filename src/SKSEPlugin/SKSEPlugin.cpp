#include "Papyrus/SOS2VR_CustomSkills.h"
#include "Config/TopologyConfig.h"
#include "Config/RuntimeConfig.h"
#include "Config/TreeConfig.h"
#include "Hooks/VRInput.h"

namespace
{
	void InitializeLog()
	{
#ifndef NDEBUG
		auto sink = std::make_shared<spdlog::sinks::msvc_sink_mt>();
		const auto level = spdlog::level::trace;
#else
		auto path = SKSE::log::log_directory();
		if (!path) {
			throw std::runtime_error("Failed to find standard SKSE logging directory");
		}

		*path /= std::format("{}.log", Plugin::NAME);
		auto sink = std::make_shared<spdlog::sinks::basic_file_sink_mt>(path->string(), true);
		const auto level = spdlog::level::info;
#endif

		auto log = std::make_shared<spdlog::logger>("global log"s, std::move(sink));
		log->set_level(level);
		log->flush_on(level);
		spdlog::set_default_logger(std::move(log));
		spdlog::set_pattern("%s(%#): [%^%l%$] %v");
	}
}

extern "C" __declspec(dllexport) bool SKSEAPI SKSEPlugin_Load(const SKSE::LoadInterface* a_skse)
{
	InitializeLog();
	spdlog::info("========================================");
	spdlog::info("{} v{} loading", Plugin::NAME, Plugin::VERSION.string());
	spdlog::info("========================================");

	try {
		SKSE::Init(a_skse);
		SKSE::AllocTrampoline(32);
		Config::RuntimeConfig::GetSingleton().Load();
		Config::TopologyConfig::GetSingleton().Load();
		Config::TreeConfig::GetSingleton().Load();

		auto* papyrus = SKSE::GetPapyrusInterface();
		papyrus->Register(
			[](RE::BSScript::IVirtualMachine* a_vm)
			{
				spdlog::info("Registering SOS2VR_CustomSkills Papyrus functions");
				Papyrus::SOS2VR_CustomSkills::RegisterFuncs(a_vm);
				return true;
			});

		auto* messaging = SKSE::GetMessagingInterface();
		messaging->RegisterListener(
			[](auto a_msg)
			{
				if (a_msg->type == SKSE::MessagingInterface::kDataLoaded) {
					spdlog::info("DataLoaded received");
					Config::RuntimeConfig::GetSingleton().Load();
					Config::TopologyConfig::GetSingleton().Load();
					Config::TreeConfig::GetSingleton().Load();
				} else if (a_msg->type == SKSE::MessagingInterface::kInputLoaded) {
					spdlog::info("InputLoaded received");
					CSFVR::VRInputSink::Install();
				}
			});
	} catch (const std::exception& e) {
		spdlog::critical("Exception during plugin load: {}", e.what());
		return false;
	} catch (...) {
		spdlog::critical("Unknown exception during plugin load");
		return false;
	}

	spdlog::info("{} loaded successfully", Plugin::NAME);
	return true;
}
