#pragma once

namespace Config
{
	class RuntimeConfig
	{
	public:
		static RuntimeConfig& GetSingleton();

		void Load();

		[[nodiscard]] std::string_view GetPluginName() const;
		[[nodiscard]] std::string_view GetMenuName() const;
		[[nodiscard]] bool GetDisableTAAWhileTreeOpen() const;

	private:
		RuntimeConfig() = default;

		std::string _pluginName = "SubclassesofSkyrimVR.esp";
		std::string _menuName = "Destiny";
		bool _disableTAAWhileTreeOpen = true;
	};
}

