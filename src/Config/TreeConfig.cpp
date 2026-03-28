#include "Config/TreeConfig.h"

#include <array>
#include <fstream>
#include <nlohmann/json.hpp>
#include <spdlog/spdlog.h>
#include <string>

namespace
{
	constexpr auto kTreeJsonPath = "Data/SKSE/Plugins/SubclassesofSkyrimVR_Tree.json";
	constexpr std::int32_t kConfigVersion = 1;
}

namespace Config
{
	TreeConfig& TreeConfig::GetSingleton()
	{
		static TreeConfig singleton;
		return singleton;
	}

	void TreeConfig::Load()
	{
		_loaded = false;
		_jsonPresetLoaded = false;
		_mcmOverrideApplied = false;
		_nodeRanks.clear();
		_perkPointOverride.reset();
		_rawPerkPointSetting = -1;
		_settingsSourcePath.clear();
		_tierSelections.fill(0);

		LoadFromJson();

		if (!_nodeRanks.empty() || _perkPointOverride.has_value()) {
			_loaded = true;
			// Destiny (node 0) is always purchased when any preset is active.
			_nodeRanks[0] = 1;
			spdlog::info(
				"TreeConfig: preset active ({} nodes purchased, perkPoints={})",
				_nodeRanks.size(),
				_perkPointOverride.has_value() ? std::to_string(_perkPointOverride.value()) : "default");
		} else {
			spdlog::info("TreeConfig: no preset active, using default progression");
		}
	}

	void TreeConfig::LoadFromJson()
	{
		std::ifstream in(kTreeJsonPath);
		if (!in.is_open()) {
			return;
		}

		nlohmann::json root;
		try {
			root = nlohmann::json::parse(in);
		} catch (const nlohmann::json::parse_error& e) {
			spdlog::error("TreeConfig: failed to parse {}: {}", kTreeJsonPath, e.what());
			return;
		}

		const auto version = root.value("version", 0);
		if (version != kConfigVersion) {
			spdlog::error("TreeConfig: unsupported version {} (expected {})", version, kConfigVersion);
			return;
		}

		if (root.contains("perkPoints") && root["perkPoints"].is_number_integer()) {
			const auto val = root["perkPoints"].get<std::int32_t>();
			if (val >= 0) {
				_perkPointOverride = val;
			}
		}

		if (root.contains("nodes") && root["nodes"].is_object()) {
			for (const auto& [key, val] : root["nodes"].items()) {
				std::int32_t nodeIndex = -1;
				try {
					nodeIndex = std::stoi(key);
				} catch (...) {
					spdlog::warn("TreeConfig: skipping invalid node key '{}'", key);
					continue;
				}

				if (nodeIndex < 0) {
					continue;
				}

				const auto rank = val.is_number_integer() ? val.get<std::int32_t>() : 0;
				if (rank > 0) {
					_nodeRanks[nodeIndex] = rank;
				}
			}
		}

		const auto hasActivePreset = !_nodeRanks.empty() || _perkPointOverride.has_value();
		if (!hasActivePreset) {
			_rawPerkPointSetting = -1;
			return;
		}

		_jsonPresetLoaded = true;
		_settingsSourcePath = kTreeJsonPath;
		_rawPerkPointSetting = _perkPointOverride.value_or(-1);
		spdlog::info("TreeConfig: loaded JSON preset ({} nodes)", _nodeRanks.size());
	}

	bool TreeConfig::IsLoaded() const { return _loaded; }
	std::optional<std::int32_t> TreeConfig::GetPerkPointOverride() const { return _perkPointOverride; }
	const std::unordered_map<std::int32_t, std::int32_t>& TreeConfig::GetNodeRanks() const { return _nodeRanks; }
	bool TreeConfig::HasJsonPreset() const { return _jsonPresetLoaded; }
	bool TreeConfig::HasMCMOverride() const { return _mcmOverrideApplied; }
	std::string_view TreeConfig::GetSettingsSourcePath() const { return _settingsSourcePath; }
	const std::array<std::int32_t, 6>& TreeConfig::GetTierSelections() const { return _tierSelections; }
	std::int32_t TreeConfig::GetRawPerkPointSetting() const { return _rawPerkPointSetting; }
}
