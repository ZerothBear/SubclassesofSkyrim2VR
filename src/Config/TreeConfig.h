#pragma once

#include <array>
#include <cstdint>
#include <optional>
#include <string>
#include <string_view>
#include <unordered_map>

namespace Config
{
	class TreeConfig
	{
	public:
		static TreeConfig& GetSingleton();

		void Load();
		[[nodiscard]] bool IsLoaded() const;

		[[nodiscard]] std::optional<std::int32_t> GetPerkPointOverride() const;
		[[nodiscard]] const std::unordered_map<std::int32_t, std::int32_t>& GetNodeRanks() const;
		[[nodiscard]] bool HasJsonPreset() const;
		[[nodiscard]] bool HasMCMOverride() const;
		[[nodiscard]] std::string_view GetSettingsSourcePath() const;
		[[nodiscard]] const std::array<std::int32_t, 6>& GetTierSelections() const;
		[[nodiscard]] std::int32_t GetRawPerkPointSetting() const;

	private:
		TreeConfig() = default;

		void LoadFromJson();

		bool _loaded{ false };
		bool _jsonPresetLoaded{ false };
		bool _mcmOverrideApplied{ false };
		std::optional<std::int32_t> _perkPointOverride;
		std::int32_t _rawPerkPointSetting{ -1 };
		std::unordered_map<std::int32_t, std::int32_t> _nodeRanks;  // nodeIndex -> rank
		std::string _settingsSourcePath;
		std::array<std::int32_t, 6> _tierSelections{ 0, 0, 0, 0, 0, 0 };
	};
}
