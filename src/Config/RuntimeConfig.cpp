#include "Config/RuntimeConfig.h"

#include <algorithm>
#include <cctype>
#include <fstream>
#include <spdlog/spdlog.h>

namespace
{
	constexpr auto kIniPath = "Data/SKSE/Plugins/SubclassesofSkyrimVR.ini";

	std::string Trim(std::string value)
	{
		auto notSpace = [](unsigned char ch) { return !std::isspace(ch); };
		value.erase(value.begin(), std::find_if(value.begin(), value.end(), notSpace));
		value.erase(std::find_if(value.rbegin(), value.rend(), notSpace).base(), value.end());
		return value;
	}

	bool ParseBool(std::string value, bool fallback)
	{
		value = Trim(std::move(value));
		std::transform(value.begin(), value.end(), value.begin(), [](unsigned char c) {
			return static_cast<char>(std::tolower(c));
		});

		if (value == "1" || value == "true" || value == "yes" || value == "on") {
			return true;
		}
		if (value == "0" || value == "false" || value == "no" || value == "off") {
			return false;
		}
		return fallback;
	}
}

namespace Config
{
	RuntimeConfig& RuntimeConfig::GetSingleton()
	{
		static RuntimeConfig singleton;
		return singleton;
	}

	void RuntimeConfig::Load()
	{
		// Defaults
		_pluginName = "SubclassesofSkyrimVR.esp";
		_menuName = "Destiny";
		_disableTAAWhileTreeOpen = true;

		std::ifstream in(kIniPath);
		if (!in.is_open()) {
			spdlog::warn("RuntimeConfig: could not open {}, using defaults", kIniPath);
			return;
		}

		std::string section;
		std::string line;
		while (std::getline(in, line)) {
			line = Trim(std::move(line));
			if (line.empty() || line[0] == ';' || line[0] == '#') {
				continue;
			}

			if (line.front() == '[' && line.back() == ']') {
				section = Trim(line.substr(1, line.size() - 2));
				continue;
			}

			const auto eq = line.find('=');
			if (eq == std::string::npos) {
				continue;
			}

			std::string key = Trim(line.substr(0, eq));
			std::string val = Trim(line.substr(eq + 1));

			if (section == "SkillMenu") {
				if (key == "PluginName") {
					if (!val.empty()) {
						_pluginName = val;
					}
				} else if (key == "MenuName") {
					if (!val.empty()) {
						_menuName = val;
					}
				}
			} else if (section == "Tree") {
				if (key == "DisableTAAWhileTreeOpen") {
					_disableTAAWhileTreeOpen = ParseBool(val, true);
				}
			}
		}

		spdlog::info(
			"RuntimeConfig loaded: PluginName='{}', MenuName='{}', DisableTAAWhileTreeOpen={}",
			_pluginName,
			_menuName,
			_disableTAAWhileTreeOpen ? "true" : "false");
	}

	std::string_view RuntimeConfig::GetPluginName() const
	{
		return _pluginName;
	}

	std::string_view RuntimeConfig::GetMenuName() const
	{
		return _menuName;
	}

	bool RuntimeConfig::GetDisableTAAWhileTreeOpen() const
	{
		return _disableTAAWhileTreeOpen;
	}
}
