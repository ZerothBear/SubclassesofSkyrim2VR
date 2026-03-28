set_xmakever("2.8.2")

local clib_path = nil
if os.isdir("lib/commonlibsse-ng") then
    clib_path = "lib/commonlibsse-ng"
elseif os.isdir("../CustomSkillsFrameworkVR/lib/commonlibsse-ng") then
    clib_path = "../CustomSkillsFrameworkVR/lib/commonlibsse-ng"
elseif os.isdir("../LoreRim Traits DLL fixed for VR/lib/commonlibsse-ng") then
    clib_path = "../LoreRim Traits DLL fixed for VR/lib/commonlibsse-ng"
end

if clib_path then
    includes(clib_path)
end

set_project("SubclassesofSkyrimVR")
set_version("0.1.0")
set_license("GPL-3.0")

set_languages("c++23")
set_warnings("allextra")
set_policy("package.requires_lock", true)

add_requires("nlohmann_json")

add_rules("mode.release")
add_rules("plugin.vsxmake.autoupdate")

target("SubclassesofSkyrimVR")
    if not clib_path then
        os.raise("commonlibsse-ng not found. Expected lib/commonlibsse-ng or ../CustomSkillsFrameworkVR/lib/commonlibsse-ng")
    end

    add_deps("commonlibsse-ng")
    add_packages("nlohmann_json")

    add_rules("commonlibsse-ng.plugin", {
        name = "SubclassesofSkyrimVR",
        author = "Subclasses of Skyrim 2 VR",
        description = "SkyrimVR custom tree bridge for Subclasses of Skyrim 2",
        options = { NO_PLUGIN_CPP = true }
    })

    add_files("src/**.cpp")
    add_headerfiles("src/**.h", "include/**.h")
    add_includedirs("src", "include")
    set_pcxxheader(path.join(os.projectdir(), "src/PCH/PCH.h"))
