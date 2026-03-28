#include "Papyrus/SOS2VR_CustomSkills.h"
#include "Config/TopologyConfig.h"
#include "Config/RuntimeConfig.h"
#include "Config/TreeConfig.h"

#include <algorithm>
#include <cctype>
#include <chrono>
#include <cstdint>
#include <ctime>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <mutex>
#include <nlohmann/json.hpp>
#include <optional>
#include <spdlog/spdlog.h>
#include <sstream>
#include <unordered_map>
#include <utility>

#define REGISTER(vm, func) vm->RegisterFunction(#func##sv, "SOS2VR_CustomSkills"sv, func)

namespace Papyrus::SOS2VR_CustomSkills
{
	namespace
	{
		constexpr auto kOpenEventName = "CSFVR_OpenPerkTree"sv;
		constexpr auto kTAASetting = "bUseTAA:Display";
		constexpr std::int32_t kDirectionUp = 0;
		constexpr std::int32_t kDirectionDown = 1;
		constexpr std::int32_t kDirectionLeft = 2;
		constexpr std::int32_t kDirectionRight = 3;
		constexpr std::int32_t kDefaultExitSentinel = -2;
		constexpr auto kStatePath = "Data/SKSE/Plugins/SubclassesofSkyrimVR_State.json";
		constexpr auto kHistoryPath = "Data/SKSE/Plugins/SubclassesofSkyrimVR_History.jsonl";
		constexpr auto kMCMSettingsPath = "Data/MCM/Settings/SubclassesofSkyrimVRMCM.ini";
		constexpr std::int32_t kProgressLogVersion = 1;

		struct TreeSession
		{
			bool useArrayFormat{ false };
			bool useNeighborNavigation{ false };
			std::int32_t nodeCount{ 0 };
			std::int32_t neighborExitSentinel{ kDefaultExitSentinel };

			std::vector<std::int32_t> nodeMaxRanks;
			std::vector<std::int32_t> nodeUnlockRules;
			std::vector<std::int32_t> edgeFromNode;
			std::vector<std::int32_t> edgeToNode;
			std::vector<std::int32_t> nodeNavUp;
			std::vector<std::int32_t> nodeNavDown;
			std::vector<std::int32_t> nodeNavLeft;
			std::vector<std::int32_t> nodeNavRight;

			std::int32_t exitNeighborUp{ -1 };
			std::int32_t exitNeighborDown{ -1 };
			std::int32_t exitNeighborLeft{ -1 };
			std::int32_t exitNeighborRight{ -1 };

			std::vector<std::int32_t> nodeRanks;
			std::vector<std::int32_t> baselineNodeRanks;
			bool hasBaseline{ false };
			std::int32_t rawPerkPoints{ 0 };
			std::int32_t perkPoints{ 0 };
			std::int32_t baselineRawPerkPoints{ 0 };
			std::uint64_t syncCount{ 0 };
		};

		struct NodeRankChange
		{
			std::int32_t nodeIndex{ 0 };
			std::int32_t previousRank{ 0 };
			std::int32_t currentRank{ 0 };
		};

		struct PersistedSessionSnapshot
		{
			std::uint32_t controllerFormID{ 0U };
			bool useArrayFormat{ false };
			bool useNeighborNavigation{ false };
			std::int32_t nodeCount{ 0 };
			std::int32_t neighborExitSentinel{ kDefaultExitSentinel };
			std::vector<std::int32_t> nodeMaxRanks;
			std::vector<std::int32_t> nodeRanks;
			std::vector<std::int32_t> baselineNodeRanks;
			std::int32_t rawPerkPoints{ 0 };
			std::int32_t effectivePerkPoints{ 0 };
			std::int32_t baselineRawPerkPoints{ 0 };
			std::uint64_t syncCount{ 0 };
		};

		struct CachedProgressSnapshot
		{
			PersistedSessionSnapshot snapshot;
			std::string updatedAtUTC;
		};

		struct SelectionTierState
		{
			const Config::TopologySelectionTier* tier{ nullptr };
			const Config::TopologyNode* node{ nullptr };
			std::int32_t currentRank{ 0 };
			std::int32_t baselineRank{ 0 };
		};

		std::mutex gTreeSessionsLock;
		std::unordered_map<std::uint32_t, TreeSession> gTreeSessions;
		std::mutex gCachedProgressSnapshotLock;
		std::optional<CachedProgressSnapshot> gCachedProgressSnapshot;

		std::string GetTimestampUTC()
		{
			const auto now = std::chrono::system_clock::now();
			const auto nowTime = std::chrono::system_clock::to_time_t(now);
			std::tm utcTime{};
			gmtime_s(&utcTime, &nowTime);

			std::ostringstream out;
			out << std::put_time(&utcTime, "%Y-%m-%dT%H:%M:%SZ");
			return out.str();
		}

		std::string FormatFormID(std::uint32_t a_formID)
		{
			return std::format("0x{:08X}", a_formID);
		}

		void EnsureParentDirectory(const std::filesystem::path& a_path)
		{
			const auto parentPath = a_path.parent_path();
			if (!parentPath.empty()) {
				std::filesystem::create_directories(parentPath);
			}
		}

		void WriteJsonFile(const std::filesystem::path& a_path, const nlohmann::json& a_root)
		{
			try {
				EnsureParentDirectory(a_path);
				std::ofstream out(a_path, std::ios::out | std::ios::trunc);
				if (!out.is_open()) {
					spdlog::error("ProgressState: failed to open {}", a_path.string());
					return;
				}

				out << a_root.dump(2) << '\n';
			} catch (const std::exception& e) {
				spdlog::error("ProgressState: failed to write {}: {}", a_path.string(), e.what());
			}
		}

		void WriteTextFile(const std::filesystem::path& a_path, std::string_view a_content)
		{
			try {
				EnsureParentDirectory(a_path);
				std::ofstream out(a_path, std::ios::out | std::ios::trunc);
				if (!out.is_open()) {
					spdlog::error("ProgressState: failed to open {}", a_path.string());
					return;
				}

				out << a_content;
			} catch (const std::exception& e) {
				spdlog::error("ProgressState: failed to write {}: {}", a_path.string(), e.what());
			}
		}

		void AppendJsonLine(const std::filesystem::path& a_path, const nlohmann::json& a_entry)
		{
			try {
				EnsureParentDirectory(a_path);
				std::ofstream out(a_path, std::ios::out | std::ios::app);
				if (!out.is_open()) {
					spdlog::error("ProgressState: failed to append {}", a_path.string());
					return;
				}

				out << a_entry.dump() << '\n';
			} catch (const std::exception& e) {
				spdlog::error("ProgressState: failed to append {}: {}", a_path.string(), e.what());
			}
		}

		void DeleteFileIfExists(const std::filesystem::path& a_path)
		{
			try {
				std::error_code error;
				std::filesystem::remove(a_path, error);
				if (error) {
					spdlog::warn("ProgressState: failed to remove {}: {}", a_path.string(), error.message());
				}
			} catch (const std::exception& e) {
				spdlog::warn("ProgressState: failed to remove {}: {}", a_path.string(), e.what());
			}
		}

		nlohmann::json MakeOptionalString(std::string_view a_value)
		{
			if (a_value.empty()) {
				return nlohmann::json(nullptr);
			}
			return std::string(a_value);
		}

		nlohmann::json MakeOptionalInt(const std::optional<std::int32_t>& a_value)
		{
			if (!a_value.has_value()) {
				return nlohmann::json(nullptr);
			}
			return a_value.value();
		}

		std::vector<std::pair<std::int32_t, std::int32_t>> CollectSortedConfiguredNodes(
			const std::unordered_map<std::int32_t, std::int32_t>& a_nodeRanks)
		{
			std::vector<std::pair<std::int32_t, std::int32_t>> configuredNodes;
			configuredNodes.reserve(a_nodeRanks.size());
			for (const auto& entry : a_nodeRanks) {
				configuredNodes.push_back(entry);
			}

			std::sort(
				configuredNodes.begin(),
				configuredNodes.end(),
				[](const auto& a_lhs, const auto& a_rhs)
				{
					return a_lhs.first < a_rhs.first;
				});

			return configuredNodes;
		}

		nlohmann::json BuildTierSelectionsJson(const std::array<std::int32_t, 6>& a_tierSelections)
		{
			return {
				{ "tier1", a_tierSelections[0] },
				{ "tier2", a_tierSelections[1] },
				{ "tier3", a_tierSelections[2] },
				{ "tier4", a_tierSelections[3] },
				{ "tier5", a_tierSelections[4] },
				{ "tier6", a_tierSelections[5] }
			};
		}

		nlohmann::json BuildConfiguredNodesJson(const Config::TreeConfig& a_treeConfig)
		{
			nlohmann::json configuredNodes = nlohmann::json::array();
			for (const auto& [nodeIndex, rank] : CollectSortedConfiguredNodes(a_treeConfig.GetNodeRanks())) {
				configuredNodes.push_back({
					{ "node_index", nodeIndex },
					{ "rank", rank }
				});
			}
			return configuredNodes;
		}

		std::int32_t GetStoredRank(
			const std::vector<std::int32_t>& a_ranks,
			std::int32_t a_nodeIndex)
		{
			if (a_nodeIndex >= 0 &&
				a_nodeIndex < static_cast<std::int32_t>(a_ranks.size())) {
				return a_ranks[static_cast<std::size_t>(a_nodeIndex)];
			}
			return 0;
		}

		std::string TrimCopy(std::string_view a_text)
		{
			std::size_t start = 0;
			std::size_t end = a_text.size();

			while (start < end &&
				std::isspace(static_cast<unsigned char>(a_text[start]))) {
				++start;
			}

			while (end > start &&
				std::isspace(static_cast<unsigned char>(a_text[end - 1]))) {
				--end;
			}

			return std::string(a_text.substr(start, end - start));
		}

		std::string NormalizeSelectionTierDescription(const Config::TopologyNode& a_node)
		{
			const auto description = TrimCopy(a_node.description);
			if (!description.starts_with("Tier ")) {
				return description;
			}

			const auto firstComma = description.find(',');
			if (firstComma == std::string::npos) {
				return description;
			}

			const auto remainder = TrimCopy(std::string_view(description).substr(firstComma + 1));
			auto stripAfterName = [&](std::string_view a_name) -> std::optional<std::string>
			{
				if (a_name.empty() ||
					remainder.size() < a_name.size() ||
					!std::equal(a_name.begin(), a_name.end(), remainder.begin())) {
					return std::nullopt;
				}

				std::size_t cursor = a_name.size();
				while (cursor < remainder.size() &&
					std::isspace(static_cast<unsigned char>(remainder[cursor]))) {
					++cursor;
				}

				if (cursor >= remainder.size() ||
					(remainder[cursor] != ',' && remainder[cursor] != '.')) {
					return std::nullopt;
				}

				++cursor;
				while (cursor < remainder.size() &&
					std::isspace(static_cast<unsigned char>(remainder[cursor]))) {
					++cursor;
				}

				auto stripped = TrimCopy(std::string_view(remainder).substr(cursor));
				if (stripped.empty()) {
					return std::nullopt;
				}

				return stripped;
			};

			if (auto stripped = stripAfterName(a_node.displayName)) {
				return stripped.value();
			}

			if (auto stripped = stripAfterName(a_node.shortName)) {
				return stripped.value();
			}

			for (const auto& alias : a_node.aliases) {
				if (auto stripped = stripAfterName(alias)) {
					return stripped.value();
				}
			}

			const auto secondComma = remainder.find(',');
			if (secondComma != std::string::npos) {
				auto stripped = TrimCopy(std::string_view(remainder).substr(secondComma + 1));
				if (!stripped.empty()) {
					return stripped;
				}
			}

			return description;
		}

		PersistedSessionSnapshot MakePersistedSnapshot(
			std::uint32_t a_controllerFormID,
			const TreeSession& a_session)
		{
			PersistedSessionSnapshot snapshot;
			snapshot.controllerFormID = a_controllerFormID;
			snapshot.useArrayFormat = a_session.useArrayFormat;
			snapshot.useNeighborNavigation = a_session.useNeighborNavigation;
			snapshot.nodeCount = a_session.nodeCount;
			snapshot.neighborExitSentinel = a_session.neighborExitSentinel;
			snapshot.nodeMaxRanks = a_session.nodeMaxRanks;
			snapshot.nodeRanks = a_session.nodeRanks;
			snapshot.baselineNodeRanks = a_session.baselineNodeRanks;
			snapshot.rawPerkPoints = a_session.rawPerkPoints;
			snapshot.effectivePerkPoints = a_session.perkPoints;
			snapshot.baselineRawPerkPoints = a_session.baselineRawPerkPoints;
			snapshot.syncCount = a_session.syncCount;
			return snapshot;
		}

		std::vector<NodeRankChange> CollectRankChanges(
			const std::vector<std::int32_t>& a_previousRanks,
			const std::vector<std::int32_t>& a_currentRanks,
			std::int32_t a_nodeCount)
		{
			std::vector<NodeRankChange> rankChanges;
			for (std::int32_t nodeIndex = 0; nodeIndex < a_nodeCount; ++nodeIndex) {
				const auto previousRank = GetStoredRank(a_previousRanks, nodeIndex);
				const auto currentRank = GetStoredRank(a_currentRanks, nodeIndex);
				if (previousRank == currentRank) {
					continue;
				}

				rankChanges.push_back({
					nodeIndex,
					previousRank,
					currentRank
				});
			}

			return rankChanges;
		}

		std::int32_t ComputeSpentPoints(const PersistedSessionSnapshot& a_snapshot)
		{
			std::int32_t spentPoints = 0;
			for (std::int32_t nodeIndex = 0; nodeIndex < a_snapshot.nodeCount; ++nodeIndex) {
				const auto currentRank = GetStoredRank(a_snapshot.nodeRanks, nodeIndex);
				const auto baselineRank = GetStoredRank(a_snapshot.baselineNodeRanks, nodeIndex);
				if (currentRank > baselineRank) {
					spentPoints += currentRank - baselineRank;
				}
			}
			return spentPoints;
		}

		std::int32_t CountActiveNodes(const PersistedSessionSnapshot& a_snapshot)
		{
			std::int32_t activeNodeCount = 0;
			for (std::int32_t nodeIndex = 0; nodeIndex < a_snapshot.nodeCount; ++nodeIndex) {
				if (GetStoredRank(a_snapshot.nodeRanks, nodeIndex) > 0) {
					++activeNodeCount;
				}
			}
			return activeNodeCount;
		}

		std::int32_t CountEarnedNodes(const PersistedSessionSnapshot& a_snapshot)
		{
			std::int32_t earnedNodeCount = 0;
			for (std::int32_t nodeIndex = 0; nodeIndex < a_snapshot.nodeCount; ++nodeIndex) {
				const auto currentRank = GetStoredRank(a_snapshot.nodeRanks, nodeIndex);
				const auto baselineRank = GetStoredRank(a_snapshot.baselineNodeRanks, nodeIndex);
				if (currentRank > baselineRank) {
					++earnedNodeCount;
				}
			}
			return earnedNodeCount;
		}

		nlohmann::json BuildActiveNodesJson(const PersistedSessionSnapshot& a_snapshot)
		{
			nlohmann::json activeNodes = nlohmann::json::array();
			for (std::int32_t nodeIndex = 0; nodeIndex < a_snapshot.nodeCount; ++nodeIndex) {
				const auto currentRank = GetStoredRank(a_snapshot.nodeRanks, nodeIndex);
				if (currentRank <= 0) {
					continue;
				}

				const auto baselineRank = GetStoredRank(a_snapshot.baselineNodeRanks, nodeIndex);
				const auto maxRank = GetStoredRank(a_snapshot.nodeMaxRanks, nodeIndex);
				activeNodes.push_back({
					{ "node_index", nodeIndex },
					{ "rank", currentRank },
					{ "baseline_rank", baselineRank },
					{ "earned_rank", (std::max)(currentRank - baselineRank, 0) },
					{ "max_rank", maxRank > 0 ? maxRank : 1 }
				});
			}
			return activeNodes;
		}

		void CacheProgressSnapshot(const PersistedSessionSnapshot& a_snapshot, std::string a_updatedAtUTC)
		{
			std::lock_guard lk(gCachedProgressSnapshotLock);
			gCachedProgressSnapshot = CachedProgressSnapshot{ a_snapshot, std::move(a_updatedAtUTC) };
		}

		std::uint32_t ParseFormIDString(std::string_view a_value)
		{
			if (a_value.empty()) {
				return 0U;
			}

			try {
				return static_cast<std::uint32_t>(std::stoul(std::string(a_value), nullptr, 16));
			} catch (...) {
				return 0U;
			}
		}

		std::optional<CachedProgressSnapshot> LoadCachedProgressSnapshotFromDisk()
		{
			std::ifstream in(kStatePath);
			if (!in.is_open()) {
				return std::nullopt;
			}

			nlohmann::json root;
			try {
				root = nlohmann::json::parse(in);
			} catch (...) {
				return std::nullopt;
			}

			CachedProgressSnapshot cached;
			cached.updatedAtUTC = root.value("updated_at_utc", "");

			const auto session = root.contains("session") && root["session"].is_object() ?
				root["session"] :
				nlohmann::json::object();
			const auto points = root.contains("points") && root["points"].is_object() ?
				root["points"] :
				nlohmann::json::object();

			cached.snapshot.controllerFormID = ParseFormIDString(session.value("controller_form_id", ""));
			cached.snapshot.nodeCount = session.value("node_count", 0);
			cached.snapshot.useArrayFormat = session.value("use_array_format", false);
			cached.snapshot.useNeighborNavigation = session.value("use_neighbor_navigation", false);
			cached.snapshot.neighborExitSentinel = session.value("neighbor_exit_sentinel", kDefaultExitSentinel);
			cached.snapshot.syncCount = session.value("sync_count", 0ULL);
			cached.snapshot.rawPerkPoints = points.value("remaining", 0);
			cached.snapshot.effectivePerkPoints = points.value("remaining_effective_native", 0);
			cached.snapshot.baselineRawPerkPoints = points.value("baseline_remaining", 0);
			cached.snapshot.nodeRanks.assign(static_cast<std::size_t>((std::max)(cached.snapshot.nodeCount, 0)), 0);
			cached.snapshot.baselineNodeRanks.assign(static_cast<std::size_t>((std::max)(cached.snapshot.nodeCount, 0)), 0);
			cached.snapshot.nodeMaxRanks.assign(static_cast<std::size_t>((std::max)(cached.snapshot.nodeCount, 0)), 0);

			if (root.contains("active_nodes") && root["active_nodes"].is_array()) {
				for (const auto& activeNode : root["active_nodes"]) {
					if (!activeNode.is_object()) {
						continue;
					}

					const auto nodeIndex = activeNode.value("node_index", -1);
					if (nodeIndex < 0 || nodeIndex >= cached.snapshot.nodeCount) {
						continue;
					}

					const auto resolvedIndex = static_cast<std::size_t>(nodeIndex);
					cached.snapshot.nodeRanks[resolvedIndex] = activeNode.value("rank", 0);
					cached.snapshot.baselineNodeRanks[resolvedIndex] = activeNode.value("baseline_rank", 0);
					cached.snapshot.nodeMaxRanks[resolvedIndex] = activeNode.value("max_rank", 1);
				}
			}

			return cached;
		}

		std::optional<CachedProgressSnapshot> GetCachedProgressSnapshot()
		{
			{
				std::lock_guard lk(gCachedProgressSnapshotLock);
				if (gCachedProgressSnapshot.has_value()) {
					return gCachedProgressSnapshot;
				}
			}

			const auto diskSnapshot = LoadCachedProgressSnapshotFromDisk();
			if (!diskSnapshot.has_value()) {
				return std::nullopt;
			}

			std::lock_guard lk(gCachedProgressSnapshotLock);
			if (!gCachedProgressSnapshot.has_value()) {
				gCachedProgressSnapshot = diskSnapshot;
			}
			return gCachedProgressSnapshot;
		}

		std::vector<SelectionTierState> BuildSelectionTierStates(const PersistedSessionSnapshot& a_snapshot)
		{
			std::vector<SelectionTierState> states;
			const auto& topology = Config::TopologyConfig::GetSingleton();
			if (!topology.IsLoaded()) {
				return states;
			}

			states.reserve(topology.GetSelectionTiers().size());
			for (const auto& tier : topology.GetSelectionTiers()) {
				SelectionTierState state;
				state.tier = &tier;

				for (const auto nodeIndex : topology.GetNodeIndicesForSelectionTier(tier.id)) {
					const auto currentRank = GetStoredRank(a_snapshot.nodeRanks, nodeIndex);
					if (currentRank <= 0) {
						continue;
					}

					state.node = topology.GetNodeByIndex(nodeIndex);
					state.currentRank = currentRank;
					state.baselineRank = GetStoredRank(a_snapshot.baselineNodeRanks, nodeIndex);
					break;
				}

				states.push_back(state);
			}

			return states;
		}

		std::optional<SelectionTierState> FindSelectionTierState(
			const PersistedSessionSnapshot& a_snapshot,
			std::int32_t a_tierOrdinal)
		{
			for (const auto& state : BuildSelectionTierStates(a_snapshot)) {
				if (state.tier && state.tier->index == a_tierOrdinal) {
					return state;
				}
			}
			return std::nullopt;
		}

		std::string GetSelectionTierStatusLabel(const SelectionTierState& a_state)
		{
			if (!a_state.node || a_state.currentRank <= 0) {
				return "Not selected";
			}
			if (a_state.currentRank > a_state.baselineRank) {
				return "Purchased";
			}
			return "Active";
		}

		std::string GetSelectionTierDescription(const SelectionTierState& a_state)
		{
			if (a_state.node && !a_state.node->description.empty()) {
				return NormalizeSelectionTierDescription(*a_state.node);
			}
			if (a_state.tier) {
				return "No perk in this tier has been selected yet.";
			}
			return "No topology selection tier data is available.";
		}

		std::vector<std::string> WrapTextByWords(
			std::string_view a_text,
			std::int32_t a_maxLineLength,
			std::int32_t a_maxLines)
		{
			const auto maxLineLength = (std::max)(a_maxLineLength, 8);
			const auto maxLines = (std::max)(a_maxLines, 1);

			std::vector<std::string> lines;
			std::string currentLine;
			std::size_t cursor = 0;

			auto skipSpaces = [&]()
			{
				while (cursor < a_text.size() &&
					std::isspace(static_cast<unsigned char>(a_text[cursor]))) {
					++cursor;
				}
			};

			while (cursor < a_text.size() &&
				static_cast<std::int32_t>(lines.size()) < maxLines) {
				skipSpaces();
				if (cursor >= a_text.size()) {
					break;
				}

				std::size_t nextCursor = cursor;
				while (nextCursor < a_text.size() &&
					!std::isspace(static_cast<unsigned char>(a_text[nextCursor]))) {
					++nextCursor;
				}

				auto word = std::string(a_text.substr(cursor, nextCursor - cursor));
				cursor = nextCursor;

				if (currentLine.empty()) {
					if (static_cast<std::int32_t>(word.size()) <= maxLineLength) {
						currentLine = std::move(word);
					} else {
						lines.push_back(word.substr(0, static_cast<std::size_t>(maxLineLength)));
						if (static_cast<std::int32_t>(lines.size()) >= maxLines) {
							break;
						}
					}
					continue;
				}

				if (static_cast<std::int32_t>(currentLine.size() + 1 + word.size()) <= maxLineLength) {
					currentLine.append(" ");
					currentLine.append(word);
					continue;
				}

				lines.push_back(std::move(currentLine));
				currentLine.clear();
				if (static_cast<std::int32_t>(lines.size()) >= maxLines) {
					break;
				}
				currentLine = std::move(word);
			}

			if (!currentLine.empty() &&
				static_cast<std::int32_t>(lines.size()) < maxLines) {
				lines.push_back(std::move(currentLine));
			}

			if (lines.empty()) {
				lines.push_back("");
			}
			return lines;
		}

		nlohmann::json BuildTopologySummaryJson()
		{
			const auto& topology = Config::TopologyConfig::GetSingleton();
			return {
				{ "loaded", topology.IsLoaded() },
				{ "source_path", MakeOptionalString(topology.GetSourcePath()) },
				{ "tree_display_name", MakeOptionalString(topology.GetTree().displayName) },
				{ "selection_tier_count", static_cast<std::int32_t>(topology.GetSelectionTiers().size()) },
				{ "node_count", static_cast<std::int32_t>(topology.GetNodes().size()) }
			};
		}

		nlohmann::json BuildSelectionTierStateJson(const PersistedSessionSnapshot& a_snapshot)
		{
			nlohmann::json tiers = nlohmann::json::array();
			for (const auto& state : BuildSelectionTierStates(a_snapshot)) {
				if (!state.tier) {
					continue;
				}

				tiers.push_back({
					{ "tier_index", state.tier->index },
					{ "tier_id", state.tier->id },
					{ "display_name", state.tier->displayName },
					{ "selected_node_id", state.node ? nlohmann::json(state.node->id) : nlohmann::json(nullptr) },
					{ "selected_node_index", state.node ? nlohmann::json(state.node->index) : nlohmann::json(nullptr) },
					{ "selected_node_name", state.node ? nlohmann::json(state.node->displayName) : nlohmann::json(nullptr) },
					{ "selected_node_description", state.node ? nlohmann::json(state.node->description) : nlohmann::json(nullptr) },
					{ "status", GetSelectionTierStatusLabel(state) },
					{ "current_rank", state.currentRank },
					{ "baseline_rank", state.baselineRank },
					{ "earned_rank", (std::max)(state.currentRank - state.baselineRank, 0) }
				});
			}
			return tiers;
		}

		nlohmann::json BuildSnapshotPayload(const PersistedSessionSnapshot& a_snapshot)
		{
			const auto& runtimeConfig = Config::RuntimeConfig::GetSingleton();
			const auto& treeConfig = Config::TreeConfig::GetSingleton();
			const auto spentPoints = ComputeSpentPoints(a_snapshot);
			const auto receivedPoints = a_snapshot.rawPerkPoints + spentPoints;

			return {
				{ "plugin", {
					{ "name", std::string(runtimeConfig.GetPluginName()) },
					{ "menu_name", std::string(runtimeConfig.GetMenuName()) },
					{ "disable_taa_while_tree_open", runtimeConfig.GetDisableTAAWhileTreeOpen() }
				} },
				{ "topology", BuildTopologySummaryJson() },
				{ "tree_config", {
					{ "loaded", treeConfig.IsLoaded() },
					{ "json_preset_loaded", treeConfig.HasJsonPreset() },
					{ "mcm_override_applied", treeConfig.HasMCMOverride() },
					{ "settings_source_path", MakeOptionalString(treeConfig.GetSettingsSourcePath()) },
					{ "tier_selections", BuildTierSelectionsJson(treeConfig.GetTierSelections()) },
					{ "perk_points_override", MakeOptionalInt(treeConfig.GetPerkPointOverride()) },
					{ "selected_nodes", BuildConfiguredNodesJson(treeConfig) }
				} },
				{ "selection_tiers", BuildSelectionTierStateJson(a_snapshot) },
				{ "points", {
					{ "remaining", a_snapshot.rawPerkPoints },
					{ "remaining_effective_native", a_snapshot.effectivePerkPoints },
					{ "spent", spentPoints },
					{ "received", receivedPoints },
					{ "baseline_remaining", a_snapshot.baselineRawPerkPoints },
					{ "accounting_mode", "current_remaining_plus_current_spent_over_baseline" },
					{ "baseline_nodes_are_not_counted_as_spent", true }
				} },
				{ "active_nodes", BuildActiveNodesJson(a_snapshot) }
			};
		}

		nlohmann::json BuildStateJson(
			const PersistedSessionSnapshot& a_snapshot,
			std::string_view a_updatedAtUTC)
		{
			nlohmann::json root = {
				{ "version", kProgressLogVersion },
				{ "updated_at_utc", std::string(a_updatedAtUTC) },
				{ "session", {
					{ "controller_form_id", FormatFormID(a_snapshot.controllerFormID) },
					{ "node_count", a_snapshot.nodeCount },
					{ "use_array_format", a_snapshot.useArrayFormat },
					{ "use_neighbor_navigation", a_snapshot.useNeighborNavigation },
					{ "neighbor_exit_sentinel", a_snapshot.neighborExitSentinel },
					{ "sync_count", a_snapshot.syncCount }
				} }
			};

			root.update(BuildSnapshotPayload(a_snapshot));
			return root;
		}

		std::string BuildMCMMirrorIni(
			const PersistedSessionSnapshot& a_snapshot,
			std::string_view a_updatedAtUTC)
		{
			const auto& topology = Config::TopologyConfig::GetSingleton();
			const auto spentPoints = ComputeSpentPoints(a_snapshot);
			const auto receivedPoints = a_snapshot.rawPerkPoints + spentPoints;
			const auto tierStates = BuildSelectionTierStates(a_snapshot);

			std::ostringstream out;
			out << "[Topology]\n";
			out << "iLoaded=" << (topology.IsLoaded() ? 1 : 0) << '\n';
			out << "iSelectionTierCount=" << topology.GetSelectionTiers().size() << '\n';
			out << "iNodeCount=" << topology.GetNodes().size() << '\n';
			out << "sSourcePath=" << topology.GetSourcePath() << '\n';
			out << "sTreeId=" << topology.GetTree().id << '\n';
			out << "sTreeDisplayName=" << topology.GetTree().displayName << '\n';
			out << "sMenuName=" << topology.GetTree().menuName << '\n';
			out << "sPluginName=" << topology.GetTree().pluginName << '\n';
			out << '\n';

			out << "[CurrentState]\n";
			out << "iVersion=" << kProgressLogVersion << '\n';
			out << "iPointsReceived=" << receivedPoints << '\n';
			out << "iPointsSpent=" << spentPoints << '\n';
			out << "iPointsRemaining=" << a_snapshot.rawPerkPoints << '\n';
			out << "iPointsRemainingEffectiveNative=" << a_snapshot.effectivePerkPoints << '\n';
			out << "iBaselineRemaining=" << a_snapshot.baselineRawPerkPoints << '\n';
			out << "iNodeCount=" << a_snapshot.nodeCount << '\n';
			out << "iActiveNodeCount=" << CountActiveNodes(a_snapshot) << '\n';
			out << "iEarnedNodeCount=" << CountEarnedNodes(a_snapshot) << '\n';
			out << "iSyncCount=" << a_snapshot.syncCount << '\n';
			out << "sControllerFormID=" << FormatFormID(a_snapshot.controllerFormID) << '\n';
			out << "sUpdatedAtUTC=" << a_updatedAtUTC << '\n';
			out << '\n';

			for (const auto& state : tierStates) {
				if (!state.tier) {
					continue;
				}

				out << "[SelectionTier" << state.tier->index << "]\n";
				out << "sTierId=" << state.tier->id << '\n';
				out << "sTierDisplayName=" << state.tier->displayName << '\n';
				out << "sSelectedNodeId=" << (state.node ? state.node->id : "") << '\n';
				out << "sSelectedNodeName=" << (state.node ? state.node->displayName : "None") << '\n';
				out << "sSelectedNodeShortName=" << (state.node ? state.node->shortName : "None") << '\n';
				out << "sSelectedNodeDescription=" << GetSelectionTierDescription(state) << '\n';
				out << "sSelectedNodeStatus=" << GetSelectionTierStatusLabel(state) << '\n';
				out << "iSelectedNodeIndex=" << (state.node ? state.node->index : -1) << '\n';
				out << "iSelectedNodeRank=" << state.currentRank << '\n';
				out << "iSelectedNodeBaselineRank=" << state.baselineRank << '\n';
				out << "iSelectedNodeEarnedRank=" << (std::max)(state.currentRank - state.baselineRank, 0) << '\n';
				out << '\n';
			}

			out << "[CurrentNodeState]\n";
			if (topology.IsLoaded()) {
				for (const auto& node : topology.GetNodes()) {
					out << "iNode_" << node.id << '=' << GetStoredRank(a_snapshot.nodeRanks, node.index) << '\n';
				}
			}
			out << '\n';

			out << "[BaselineNodeState]\n";
			if (topology.IsLoaded()) {
				for (const auto& node : topology.GetNodes()) {
					out << "iNode_" << node.id << '=' << GetStoredRank(a_snapshot.baselineNodeRanks, node.index) << '\n';
				}
			}

			return out.str();
		}

		nlohmann::json BuildHistoryJson(
			std::string_view a_event,
			const PersistedSessionSnapshot& a_snapshot,
			const std::vector<NodeRankChange>& a_rankChanges,
			std::int32_t a_rawPointDelta,
			std::int32_t a_effectivePointDelta)
		{
			nlohmann::json root = {
				{ "version", kProgressLogVersion },
				{ "timestamp_utc", GetTimestampUTC() },
				{ "event", std::string(a_event) },
				{ "controller_form_id", FormatFormID(a_snapshot.controllerFormID) },
				{ "sync_count", a_snapshot.syncCount }
			};

			if (!a_rankChanges.empty() || a_rawPointDelta != 0 || a_effectivePointDelta != 0) {
				nlohmann::json changedNodes = nlohmann::json::array();
				for (const auto& change : a_rankChanges) {
					changedNodes.push_back({
						{ "node_index", change.nodeIndex },
						{ "previous_rank", change.previousRank },
						{ "current_rank", change.currentRank },
						{ "delta", change.currentRank - change.previousRank }
					});
				}

				root["delta"] = {
					{ "remaining_points", a_rawPointDelta },
					{ "remaining_effective_native", a_effectivePointDelta },
					{ "changed_nodes", std::move(changedNodes) }
				};
			}

			root.update(BuildSnapshotPayload(a_snapshot));
			return root;
		}

		void PersistProgressSnapshot(const PersistedSessionSnapshot& a_snapshot)
		{
			const auto updatedAtUTC = GetTimestampUTC();
			CacheProgressSnapshot(a_snapshot, updatedAtUTC);
			WriteJsonFile(kStatePath, BuildStateJson(a_snapshot, updatedAtUTC));
			WriteTextFile(kMCMSettingsPath, BuildMCMMirrorIni(a_snapshot, updatedAtUTC));
		}

		void ClearPersistedProgressSnapshot()
		{
			{
				std::lock_guard lk(gCachedProgressSnapshotLock);
				gCachedProgressSnapshot.reset();
			}

			DeleteFileIfExists(kStatePath);
			DeleteFileIfExists(kMCMSettingsPath);
		}

		void AppendProgressHistory(
			std::string_view a_event,
			const PersistedSessionSnapshot& a_snapshot,
			const std::vector<NodeRankChange>& a_rankChanges,
			std::int32_t a_rawPointDelta,
			std::int32_t a_effectivePointDelta)
		{
			AppendJsonLine(
				kHistoryPath,
				BuildHistoryJson(
					a_event,
					a_snapshot,
					a_rankChanges,
					a_rawPointDelta,
					a_effectivePointDelta));
		}

		bool CanPreserveProgressState(
			const TreeSession& a_previousSession,
			bool a_useArrayFormat,
			bool a_useNeighborNavigation,
			std::int32_t a_nodeCount,
			const std::vector<std::int32_t>& a_nodeMaxRanks)
		{
			if (!a_previousSession.hasBaseline || a_previousSession.syncCount == 0) {
				return false;
			}
			if (a_previousSession.useArrayFormat != a_useArrayFormat ||
				a_previousSession.useNeighborNavigation != a_useNeighborNavigation ||
				a_previousSession.nodeCount != a_nodeCount) {
				return false;
			}
			if (a_previousSession.nodeMaxRanks != a_nodeMaxRanks) {
				return false;
			}
			if (static_cast<std::int32_t>(a_previousSession.nodeRanks.size()) != a_nodeCount ||
				static_cast<std::int32_t>(a_previousSession.baselineNodeRanks.size()) != a_nodeCount) {
				return false;
			}
			return true;
		}

		void CopyProgressState(const TreeSession& a_previousSession, TreeSession& a_session)
		{
			a_session.nodeRanks = a_previousSession.nodeRanks;
			a_session.baselineNodeRanks = a_previousSession.baselineNodeRanks;
			a_session.hasBaseline = a_previousSession.hasBaseline;
			a_session.rawPerkPoints = a_previousSession.rawPerkPoints;
			a_session.perkPoints = a_previousSession.perkPoints;
			a_session.baselineRawPerkPoints = a_previousSession.baselineRawPerkPoints;
			a_session.syncCount = a_previousSession.syncCount;
		}

		RE::Setting* GetTAASetting()
		{
			return RE::GetINISetting(kTAASetting);
		}

		std::uint32_t GetSessionKey(const RE::TESForm* a_controller)
		{
			return a_controller ? a_controller->formID : 0U;
		}

		bool IsNodeIndexValid(const TreeSession& a_session, std::int32_t a_nodeIndex)
		{
			return a_nodeIndex >= 0 && a_nodeIndex < a_session.nodeCount;
		}

		std::int32_t GetNodeRank(const TreeSession& a_session, std::int32_t a_nodeIndex)
		{
			if (IsNodeIndexValid(a_session, a_nodeIndex)) {
				return a_session.nodeRanks[static_cast<std::size_t>(a_nodeIndex)];
			}
			return 0;
		}

		std::int32_t GetNodeMaxRank(const TreeSession& a_session, std::int32_t a_nodeIndex)
		{
			if (a_nodeIndex >= 0 &&
				a_nodeIndex < static_cast<std::int32_t>(a_session.nodeMaxRanks.size())) {
				const auto maxRank = a_session.nodeMaxRanks[static_cast<std::size_t>(a_nodeIndex)];
				if (maxRank > 0) {
					return maxRank;
				}
			}
			return 1;
		}

		std::int32_t GetNodeUnlockRule(const TreeSession& a_session, std::int32_t a_nodeIndex)
		{
			if (a_nodeIndex >= 0 &&
				a_nodeIndex < static_cast<std::int32_t>(a_session.nodeUnlockRules.size())) {
				const auto rawRule = a_session.nodeUnlockRules[static_cast<std::size_t>(a_nodeIndex)];
				if (rawRule >= 0 && rawRule <= 2) {
					return rawRule;
				}
			}

			if (a_nodeIndex == 0) {
				return 0;
			}
			return 1;
		}

		bool IsNodePurchased(const TreeSession& a_session, std::int32_t a_nodeIndex)
		{
			return GetNodeRank(a_session, a_nodeIndex) > 0;
		}

		bool IsNodeUnlockedByRule(const TreeSession& a_session, std::int32_t a_nodeIndex)
		{
			if (!IsNodeIndexValid(a_session, a_nodeIndex)) {
				return false;
			}

			if (IsNodePurchased(a_session, a_nodeIndex)) {
				return true;
			}

			if (!a_session.useArrayFormat) {
				if (a_nodeIndex == 0) {
					return true;
				}
				if (a_nodeIndex == 1 && IsNodePurchased(a_session, 0)) {
					return true;
				}
				if (a_nodeIndex == 2 && IsNodePurchased(a_session, 1)) {
					return true;
				}
				return false;
			}

			const auto unlockRule = GetNodeUnlockRule(a_session, a_nodeIndex);
			if (unlockRule == 0) {
				return true;
			}

			const auto edgeCount =
				(std::min)(a_session.edgeFromNode.size(), a_session.edgeToNode.size());
			std::int32_t parentCount = 0;
			std::int32_t purchasedParents = 0;

			for (std::size_t i = 0; i < edgeCount; ++i) {
				if (a_session.edgeToNode[i] != a_nodeIndex) {
					continue;
				}

				const auto parentNode = a_session.edgeFromNode[i];
				if (!IsNodeIndexValid(a_session, parentNode)) {
					continue;
				}

				++parentCount;
				if (IsNodePurchased(a_session, parentNode)) {
					++purchasedParents;
				}
			}

			if (parentCount <= 0) {
				return a_nodeIndex == 0;
			}

			if (unlockRule == 2) {
				return purchasedParents > 0;
			}
			return purchasedParents == parentCount;
		}

		std::int32_t GetNodeState(const TreeSession& a_session, std::int32_t a_nodeIndex)
		{
			if (!IsNodeIndexValid(a_session, a_nodeIndex)) {
				return 0;
			}
			if (IsNodePurchased(a_session, a_nodeIndex)) {
				return 2;
			}
			return IsNodeUnlockedByRule(a_session, a_nodeIndex) ? 1 : 0;
		}

		std::int32_t GetDirectionalNeighbor(
			const std::vector<std::int32_t>& a_neighbors,
			std::int32_t a_nodeIndex)
		{
			if (a_nodeIndex >= 0 &&
				a_nodeIndex < static_cast<std::int32_t>(a_neighbors.size())) {
				return a_neighbors[static_cast<std::size_t>(a_nodeIndex)];
			}
			return -1;
		}

		std::int32_t ResolveNeighborSlot(
			const TreeSession& a_session,
			std::int32_t a_currentSlot,
			std::int32_t a_direction)
		{
			if (!a_session.useArrayFormat || !a_session.useNeighborNavigation) {
				return -1;
			}

			const auto nodeTotal = a_session.nodeCount;
			const auto exitSlot = nodeTotal;

			if (a_currentSlot == exitSlot) {
				std::int32_t exitNeighbor = -1;
				if (a_direction == kDirectionUp) {
					exitNeighbor = a_session.exitNeighborUp;
				} else if (a_direction == kDirectionDown) {
					exitNeighbor = a_session.exitNeighborDown;
				} else if (a_direction == kDirectionLeft) {
					exitNeighbor = a_session.exitNeighborLeft;
				} else if (a_direction == kDirectionRight) {
					exitNeighbor = a_session.exitNeighborRight;
				}

				if (IsNodeIndexValid(a_session, exitNeighbor)) {
					return exitNeighbor;
				}
				return -1;
			}

			if (!IsNodeIndexValid(a_session, a_currentSlot)) {
				return -1;
			}

			std::int32_t neighbor = -1;
			if (a_direction == kDirectionUp) {
				neighbor = GetDirectionalNeighbor(a_session.nodeNavUp, a_currentSlot);
			} else if (a_direction == kDirectionDown) {
				neighbor = GetDirectionalNeighbor(a_session.nodeNavDown, a_currentSlot);
			} else if (a_direction == kDirectionLeft) {
				neighbor = GetDirectionalNeighbor(a_session.nodeNavLeft, a_currentSlot);
			} else if (a_direction == kDirectionRight) {
				neighbor = GetDirectionalNeighbor(a_session.nodeNavRight, a_currentSlot);
			}

			if (IsNodeIndexValid(a_session, neighbor)) {
				return neighbor;
			}
			if (neighbor == a_session.neighborExitSentinel) {
				return exitSlot;
			}
			return -1;
		}

		std::vector<std::int32_t> CollectChildNodes(
			const TreeSession& a_session,
			std::int32_t a_parentIndex)
		{
			std::vector<std::int32_t> result;

			if (!IsNodeIndexValid(a_session, a_parentIndex)) {
				return result;
			}

			const auto edgeCount =
				(std::min)(a_session.edgeFromNode.size(), a_session.edgeToNode.size());
			result.reserve(edgeCount);

			for (std::size_t i = 0; i < edgeCount; ++i) {
				if (a_session.edgeFromNode[i] != a_parentIndex) {
					continue;
				}

				const auto childIndex = a_session.edgeToNode[i];
				if (IsNodeIndexValid(a_session, childIndex)) {
					result.push_back(childIndex);
				}
			}

			return result;
		}
	}

	std::int32_t GetAPIVersion(RE::StaticFunctionTag*)
	{
		return 5;
	}

	bool IsTopologyLoaded(RE::StaticFunctionTag*)
	{
		return Config::TopologyConfig::GetSingleton().IsLoaded();
	}

	bool HasCurrentProgressSnapshot(RE::StaticFunctionTag*)
	{
		return GetCachedProgressSnapshot().has_value();
	}

	void ClearCurrentProgressSnapshot(RE::StaticFunctionTag*)
	{
		ClearPersistedProgressSnapshot();
	}

	void OpenCustomSkillMenu(RE::StaticFunctionTag*, std::string asSkillId)
	{
		const auto& cfg = Config::RuntimeConfig::GetSingleton();
		const std::string expectedMenu{ cfg.GetMenuName() };
		if (!expectedMenu.empty() && asSkillId != expectedMenu) {
			spdlog::warn(
				"OpenCustomSkillMenu: rejected skill id '{}' (expected '{}')",
				asSkillId,
				expectedMenu);
			return;
		}

		spdlog::info("OpenCustomSkillMenu: dispatching {} for '{}'", kOpenEventName, asSkillId);

		auto* eventSource = SKSE::GetModCallbackEventSource();
		if (!eventSource) {
			spdlog::error("OpenCustomSkillMenu: mod callback event source unavailable");
			return;
		}

		SKSE::ModCallbackEvent ev{
			RE::BSFixedString(kOpenEventName),
			RE::BSFixedString(asSkillId),
			0.0f,
			nullptr
		};
		eventSource->SendEvent(&ev);
	}

	bool GetTAAEnabled(RE::StaticFunctionTag*)
	{
		auto* setting = GetTAASetting();
		if (!setting) {
			spdlog::warn("GetTAAEnabled: could not resolve {}", kTAASetting);
			return true;
		}
		if (setting->GetType() != RE::Setting::Type::kBool) {
			spdlog::warn("GetTAAEnabled: setting '{}' is not bool", kTAASetting);
			return true;
		}
		return setting->GetBool();
	}

	void SetTAAEnabled(RE::StaticFunctionTag*, bool abEnabled)
	{
		auto* setting = GetTAASetting();
		if (!setting) {
			spdlog::warn("SetTAAEnabled: could not resolve {}", kTAASetting);
			return;
		}
		if (setting->GetType() != RE::Setting::Type::kBool) {
			spdlog::warn("SetTAAEnabled: setting '{}' is not bool", kTAASetting);
			return;
		}
		setting->data.b = abEnabled;
		spdlog::info("SetTAAEnabled: {} -> {}", kTAASetting, abEnabled ? "true" : "false");
	}

	bool GetDisableTAAWhileTreeOpen(RE::StaticFunctionTag*)
	{
		return Config::RuntimeConfig::GetSingleton().GetDisableTAAWhileTreeOpen();
	}

	std::int32_t GetSelectionTierCount(RE::StaticFunctionTag*)
	{
		return static_cast<std::int32_t>(Config::TopologyConfig::GetSingleton().GetSelectionTiers().size());
	}

	std::string GetSelectionTierDisplayName(RE::StaticFunctionTag*, std::int32_t aiTierOrdinal)
	{
		const auto* tier = Config::TopologyConfig::GetSingleton().GetSelectionTierByOrdinal(aiTierOrdinal);
		return tier ? tier->displayName : "";
	}

	std::string GetSelectionTierSelectedNodeName(RE::StaticFunctionTag*, std::int32_t aiTierOrdinal)
	{
		const auto cachedSnapshot = GetCachedProgressSnapshot();
		if (!cachedSnapshot.has_value()) {
			return "";
		}

		const auto state = FindSelectionTierState(cachedSnapshot->snapshot, aiTierOrdinal);
		if (!state.has_value() || !state->node) {
			return "";
		}

		return state->node->displayName;
	}

	std::string GetSelectionTierSelectedNodeDescription(RE::StaticFunctionTag*, std::int32_t aiTierOrdinal)
	{
		const auto* tier = Config::TopologyConfig::GetSingleton().GetSelectionTierByOrdinal(aiTierOrdinal);
		if (!tier) {
			return "";
		}

		const auto cachedSnapshot = GetCachedProgressSnapshot();
		if (!cachedSnapshot.has_value()) {
			return "No runtime snapshot is available yet.";
		}

		const auto state = FindSelectionTierState(cachedSnapshot->snapshot, aiTierOrdinal);
		if (!state.has_value()) {
			return "";
		}

		return GetSelectionTierDescription(state.value());
	}

	std::vector<std::string> GetSelectionTierSelectedNodeDescriptionLines(
		RE::StaticFunctionTag*,
		std::int32_t aiTierOrdinal,
		std::int32_t aiMaxLineLength,
		std::int32_t aiMaxLines)
	{
		return WrapTextByWords(
			GetSelectionTierSelectedNodeDescription(nullptr, aiTierOrdinal),
			aiMaxLineLength,
			aiMaxLines);
	}

	bool IsSelectionTierSelectedNodeEarned(RE::StaticFunctionTag*, std::int32_t aiTierOrdinal)
	{
		const auto cachedSnapshot = GetCachedProgressSnapshot();
		if (!cachedSnapshot.has_value()) {
			return false;
		}

		const auto state = FindSelectionTierState(cachedSnapshot->snapshot, aiTierOrdinal);
		return state.has_value() && state->node &&
			state->currentRank > state->baselineRank;
	}

	std::int32_t GetCurrentPointsRemaining(RE::StaticFunctionTag*)
	{
		const auto cachedSnapshot = GetCachedProgressSnapshot();
		return cachedSnapshot.has_value() ? cachedSnapshot->snapshot.rawPerkPoints : 0;
	}

	std::int32_t GetCurrentPointsSpent(RE::StaticFunctionTag*)
	{
		const auto cachedSnapshot = GetCachedProgressSnapshot();
		return cachedSnapshot.has_value() ? ComputeSpentPoints(cachedSnapshot->snapshot) : 0;
	}

	std::int32_t GetCurrentPointsReceived(RE::StaticFunctionTag*)
	{
		const auto cachedSnapshot = GetCachedProgressSnapshot();
		if (!cachedSnapshot.has_value()) {
			return 0;
		}

		return cachedSnapshot->snapshot.rawPerkPoints + ComputeSpentPoints(cachedSnapshot->snapshot);
	}

	std::int32_t GetCurrentBaselineRemainingPoints(RE::StaticFunctionTag*)
	{
		const auto cachedSnapshot = GetCachedProgressSnapshot();
		return cachedSnapshot.has_value() ? cachedSnapshot->snapshot.baselineRawPerkPoints : 0;
	}

	std::int32_t GetCurrentActiveNodeCount(RE::StaticFunctionTag*)
	{
		const auto cachedSnapshot = GetCachedProgressSnapshot();
		return cachedSnapshot.has_value() ? CountActiveNodes(cachedSnapshot->snapshot) : 0;
	}

	std::int32_t GetCurrentEarnedNodeCount(RE::StaticFunctionTag*)
	{
		const auto cachedSnapshot = GetCachedProgressSnapshot();
		return cachedSnapshot.has_value() ? CountEarnedNodes(cachedSnapshot->snapshot) : 0;
	}

	std::string GetCurrentSnapshotUpdatedAtUTC(RE::StaticFunctionTag*)
	{
		const auto cachedSnapshot = GetCachedProgressSnapshot();
		return cachedSnapshot.has_value() ? cachedSnapshot->updatedAtUTC : "";
	}

	bool ConfigureTreeSession(
		RE::StaticFunctionTag*,
		RE::TESForm* akController,
		bool abUseArrayFormat,
		bool abUseNeighborNavigation,
		std::int32_t aiNodeCount,
		std::vector<std::int32_t> aiNodeMaxRanks,
		std::vector<std::int32_t> aiNodeUnlockRules,
		std::vector<std::int32_t> aiEdgeFromNode,
		std::vector<std::int32_t> aiEdgeToNode,
		std::vector<std::int32_t> aiNodeNavUp,
		std::vector<std::int32_t> aiNodeNavDown,
		std::vector<std::int32_t> aiNodeNavLeft,
		std::vector<std::int32_t> aiNodeNavRight,
		std::int32_t aiExitNeighborUp,
		std::int32_t aiExitNeighborDown,
		std::int32_t aiExitNeighborLeft,
		std::int32_t aiExitNeighborRight,
		std::int32_t aiNeighborExitSentinel)
	{
		const auto key = GetSessionKey(akController);
		if (key == 0U) {
			spdlog::warn("ConfigureTreeSession: rejected null controller");
			return false;
		}

		auto resolvedNodeCount = aiNodeCount;
		if (resolvedNodeCount <= 0) {
			if (abUseArrayFormat && !aiNodeMaxRanks.empty()) {
				resolvedNodeCount =
					static_cast<std::int32_t>(aiNodeMaxRanks.size());
			} else {
				resolvedNodeCount = 3;
			}
		}

		if (resolvedNodeCount <= 0 || resolvedNodeCount > 512) {
			spdlog::warn(
				"ConfigureTreeSession: invalid node count {} for controller {:08X}",
				resolvedNodeCount,
				key);
			return false;
		}

		TreeSession session;
		session.useArrayFormat = abUseArrayFormat;
		session.useNeighborNavigation = abUseNeighborNavigation;
		session.nodeCount = resolvedNodeCount;
		session.neighborExitSentinel = aiNeighborExitSentinel;

		session.nodeMaxRanks = std::move(aiNodeMaxRanks);
		session.nodeUnlockRules = std::move(aiNodeUnlockRules);
		session.edgeFromNode = std::move(aiEdgeFromNode);
		session.edgeToNode = std::move(aiEdgeToNode);
		session.nodeNavUp = std::move(aiNodeNavUp);
		session.nodeNavDown = std::move(aiNodeNavDown);
		session.nodeNavLeft = std::move(aiNodeNavLeft);
		session.nodeNavRight = std::move(aiNodeNavRight);

		session.exitNeighborUp = aiExitNeighborUp;
		session.exitNeighborDown = aiExitNeighborDown;
		session.exitNeighborLeft = aiExitNeighborLeft;
		session.exitNeighborRight = aiExitNeighborRight;

		session.nodeRanks.assign(static_cast<std::size_t>(resolvedNodeCount), 0);
		session.baselineNodeRanks.assign(static_cast<std::size_t>(resolvedNodeCount), 0);
		session.rawPerkPoints = 0;
		session.perkPoints = 0;
		session.baselineRawPerkPoints = 0;
		session.syncCount = 0;
		auto preservedProgressState = false;

		{
			std::lock_guard lk(gTreeSessionsLock);
			const auto existing = gTreeSessions.find(key);
			if (existing != gTreeSessions.end() &&
				CanPreserveProgressState(
					existing->second,
					abUseArrayFormat,
					abUseNeighborNavigation,
					resolvedNodeCount,
					session.nodeMaxRanks)) {
				CopyProgressState(existing->second, session);
				preservedProgressState = true;
			}
			gTreeSessions[key] = std::move(session);
		}

		spdlog::info(
			"ConfigureTreeSession: controller {:08X} nodeCount={} array={} nav={} preserveProgress={}",
			key,
			resolvedNodeCount,
			abUseArrayFormat ? "true" : "false",
			abUseNeighborNavigation ? "true" : "false",
			preservedProgressState ? "true" : "false");
		return true;
	}

	void SyncTreeProgress(
		RE::StaticFunctionTag*,
		RE::TESForm* akController,
		std::vector<std::int32_t> aiNodeRanks,
		std::int32_t aiPerkPoints)
	{
		const auto key = GetSessionKey(akController);
		if (key == 0U) {
			return;
		}

		PersistedSessionSnapshot snapshot;
		std::vector<NodeRankChange> rankChanges;
		std::int32_t rawPointDelta = 0;
		std::int32_t effectivePointDelta = 0;
		bool historyInitialized = false;
		bool historyChanged = false;

		{
			std::lock_guard lk(gTreeSessionsLock);
			const auto it = gTreeSessions.find(key);
			if (it == gTreeSessions.end()) {
				return;
			}

			auto& session = it->second;
			const auto previousRanks = session.nodeRanks;
			const auto previousRawPerkPoints = session.rawPerkPoints;
			const auto previousEffectivePerkPoints = session.perkPoints;
			const auto hadBaseline = session.hasBaseline;

			session.syncCount += 1;
			session.rawPerkPoints = std::max<std::int32_t>(aiPerkPoints, 0);
			session.perkPoints = session.rawPerkPoints;

			for (std::int32_t i = 0; i < session.nodeCount; ++i) {
				std::int32_t rank = 0;
				if (i >= 0 && i < static_cast<std::int32_t>(aiNodeRanks.size())) {
					rank = aiNodeRanks[static_cast<std::size_t>(i)];
				}
				session.nodeRanks[static_cast<std::size_t>(i)] =
					std::max<std::int32_t>(rank, 0);
			}

			// Apply JSON preset overrides (node ranks + perk points)
			const auto& treeConfig = Config::TreeConfig::GetSingleton();
			if (treeConfig.IsLoaded()) {
				for (const auto& [nodeIndex, rank] : treeConfig.GetNodeRanks()) {
					if (nodeIndex >= 0 && nodeIndex < session.nodeCount) {
						session.nodeRanks[static_cast<std::size_t>(nodeIndex)] = rank;
					}
				}

				auto ppOverride = treeConfig.GetPerkPointOverride();
				if (ppOverride.has_value()) {
					session.perkPoints = std::max<std::int32_t>(ppOverride.value(), 0);
				}
			}

			if (!session.hasBaseline) {
				session.hasBaseline = true;
				session.baselineNodeRanks = session.nodeRanks;
				session.baselineRawPerkPoints = session.rawPerkPoints;
			}

			snapshot = MakePersistedSnapshot(key, session);
			rawPointDelta = session.rawPerkPoints - previousRawPerkPoints;
			effectivePointDelta = session.perkPoints - previousEffectivePerkPoints;

			if (!hadBaseline) {
				historyInitialized = true;
			} else {
				rankChanges = CollectRankChanges(previousRanks, session.nodeRanks, session.nodeCount);
				historyChanged =
					!rankChanges.empty() || rawPointDelta != 0 || effectivePointDelta != 0;
			}
		}

		PersistProgressSnapshot(snapshot);
		if (historyInitialized) {
			AppendProgressHistory("progress_initialized", snapshot, {}, 0, 0);
		} else if (historyChanged) {
			AppendProgressHistory(
				"progress_changed",
				snapshot,
				rankChanges,
				rawPointDelta,
				effectivePointDelta);
		}
	}

	void ClearTreeSession(RE::StaticFunctionTag*, RE::TESForm* akController)
	{
		const auto key = GetSessionKey(akController);
		if (key == 0U) {
			return;
		}

		std::lock_guard lk(gTreeSessionsLock);
		gTreeSessions.erase(key);
	}

	std::int32_t GetNodeStateNative(
		RE::StaticFunctionTag*,
		RE::TESForm* akController,
		std::int32_t aiNodeIndex)
	{
		const auto key = GetSessionKey(akController);
		if (key == 0U) {
			return 0;
		}

		std::lock_guard lk(gTreeSessionsLock);
		const auto it = gTreeSessions.find(key);
		if (it == gTreeSessions.end()) {
			return 0;
		}

		return GetNodeState(it->second, aiNodeIndex);
	}

	bool IsNodeUnlockedNative(
		RE::StaticFunctionTag*,
		RE::TESForm* akController,
		std::int32_t aiNodeIndex)
	{
		const auto key = GetSessionKey(akController);
		if (key == 0U) {
			return false;
		}

		std::lock_guard lk(gTreeSessionsLock);
		const auto it = gTreeSessions.find(key);
		if (it == gTreeSessions.end()) {
			return false;
		}

		return IsNodeUnlockedByRule(it->second, aiNodeIndex);
	}

	bool CanPurchaseNodeNative(
		RE::StaticFunctionTag*,
		RE::TESForm* akController,
		std::int32_t aiNodeIndex)
	{
		const auto key = GetSessionKey(akController);
		if (key == 0U) {
			return false;
		}

		std::lock_guard lk(gTreeSessionsLock);
		const auto it = gTreeSessions.find(key);
		if (it == gTreeSessions.end()) {
			return false;
		}

		const auto& session = it->second;
		if (!IsNodeIndexValid(session, aiNodeIndex)) {
			return false;
		}
		if (GetNodeRank(session, aiNodeIndex) >= GetNodeMaxRank(session, aiNodeIndex)) {
			return false;
		}
		if (session.perkPoints <= 0) {
			return false;
		}
		return IsNodeUnlockedByRule(session, aiNodeIndex);
	}

	std::int32_t ResolveNeighborSlotNative(
		RE::StaticFunctionTag*,
		RE::TESForm* akController,
		std::int32_t aiCurrentSlot,
		std::int32_t aiDirection)
	{
		const auto key = GetSessionKey(akController);
		if (key == 0U) {
			return -1;
		}

		std::lock_guard lk(gTreeSessionsLock);
		const auto it = gTreeSessions.find(key);
		if (it == gTreeSessions.end()) {
			return -1;
		}

		return ResolveNeighborSlot(it->second, aiCurrentSlot, aiDirection);
	}

	std::vector<std::int32_t> GetChildNodesNative(
		RE::StaticFunctionTag*,
		RE::TESForm* akController,
		std::int32_t aiParentIndex)
	{
		const auto key = GetSessionKey(akController);
		if (key == 0U) {
			return {};
		}

		std::lock_guard lk(gTreeSessionsLock);
		const auto it = gTreeSessions.find(key);
		if (it == gTreeSessions.end()) {
			return {};
		}

		return CollectChildNodes(it->second, aiParentIndex);
	}

	bool RegisterFuncs(RE::BSScript::IVirtualMachine* a_vm)
	{
		REGISTER(a_vm, GetAPIVersion);
		REGISTER(a_vm, IsTopologyLoaded);
		REGISTER(a_vm, HasCurrentProgressSnapshot);
		REGISTER(a_vm, ClearCurrentProgressSnapshot);
		REGISTER(a_vm, OpenCustomSkillMenu);
		REGISTER(a_vm, GetTAAEnabled);
		REGISTER(a_vm, SetTAAEnabled);
		REGISTER(a_vm, GetDisableTAAWhileTreeOpen);
		REGISTER(a_vm, GetSelectionTierCount);
		REGISTER(a_vm, GetSelectionTierDisplayName);
		REGISTER(a_vm, GetSelectionTierSelectedNodeName);
		REGISTER(a_vm, GetSelectionTierSelectedNodeDescription);
		REGISTER(a_vm, GetSelectionTierSelectedNodeDescriptionLines);
		REGISTER(a_vm, IsSelectionTierSelectedNodeEarned);
		REGISTER(a_vm, GetCurrentPointsRemaining);
		REGISTER(a_vm, GetCurrentPointsSpent);
		REGISTER(a_vm, GetCurrentPointsReceived);
		REGISTER(a_vm, GetCurrentBaselineRemainingPoints);
		REGISTER(a_vm, GetCurrentActiveNodeCount);
		REGISTER(a_vm, GetCurrentEarnedNodeCount);
		REGISTER(a_vm, GetCurrentSnapshotUpdatedAtUTC);
		REGISTER(a_vm, ConfigureTreeSession);
		REGISTER(a_vm, SyncTreeProgress);
		REGISTER(a_vm, ClearTreeSession);
		REGISTER(a_vm, GetNodeStateNative);
		REGISTER(a_vm, IsNodeUnlockedNative);
		REGISTER(a_vm, CanPurchaseNodeNative);
		REGISTER(a_vm, ResolveNeighborSlotNative);
		REGISTER(a_vm, GetChildNodesNative);
		return true;
	}
}
