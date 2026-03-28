#include "Config/TopologyConfig.h"

#include <algorithm>
#include <fstream>
#include <nlohmann/json.hpp>
#include <spdlog/spdlog.h>

namespace
{
	constexpr auto kTopologyJsonPath = "Data/SKSE/Plugins/SubclassesofSkyrimVR_Topology.json";
	constexpr std::int32_t kTopologySchemaVersion = 1;
	const std::vector<std::int32_t> kEmptyNodeIndices;
}

namespace Config
{
	TopologyConfig& TopologyConfig::GetSingleton()
	{
		static TopologyConfig singleton;
		return singleton;
	}

	void TopologyConfig::Load()
	{
		_loaded = false;
		_sourcePath.clear();
		_tree = {};
		_selectionTiers.clear();
		_nodes.clear();
		_nodeIndexToPosition.clear();
		_nodeIdToPosition.clear();
		_selectionTierNodeIndices.clear();

		std::ifstream in(kTopologyJsonPath);
		if (!in.is_open()) {
			spdlog::warn("TopologyConfig: could not open {}", kTopologyJsonPath);
			return;
		}

		nlohmann::json root;
		try {
			root = nlohmann::json::parse(in);
		} catch (const nlohmann::json::parse_error& e) {
			spdlog::error("TopologyConfig: failed to parse {}: {}", kTopologyJsonPath, e.what());
			return;
		}

		if (root.value("schemaVersion", 0) != kTopologySchemaVersion) {
			spdlog::error(
				"TopologyConfig: unsupported schemaVersion {} (expected {})",
				root.value("schemaVersion", 0),
				kTopologySchemaVersion);
			return;
		}

		if (!root.contains("tree") || !root["tree"].is_object()) {
			spdlog::error("TopologyConfig: missing required tree object");
			return;
		}

		const auto& treeRoot = root["tree"];
		_tree.id = treeRoot.value("id", "");
		_tree.displayName = treeRoot.value("displayName", "");
		_tree.menuName = treeRoot.value("menuName", "");
		_tree.pluginName = treeRoot.value("pluginName", "");
		_tree.rootNodeId = treeRoot.value("rootNodeId", "");
		_tree.nodeCount = treeRoot.value("nodeCount", 0);

		if (root.contains("selectionTiers") && root["selectionTiers"].is_array()) {
			for (const auto& tierRoot : root["selectionTiers"]) {
				if (!tierRoot.is_object()) {
					continue;
				}

				TopologySelectionTier tier;
				tier.id = tierRoot.value("id", "");
				tier.index = tierRoot.value("index", 0);
				tier.displayName = tierRoot.value("displayName", "");
				tier.settingId = tierRoot.value("settingId", "");
				tier.allowNone = tierRoot.value("allowNone", true);

				if (tier.id.empty() || tier.index <= 0) {
					spdlog::warn("TopologyConfig: skipping invalid selection tier");
					continue;
				}

				_selectionTiers.push_back(std::move(tier));
			}
		}

		std::sort(
			_selectionTiers.begin(),
			_selectionTiers.end(),
			[](const auto& a_lhs, const auto& a_rhs)
			{
				return a_lhs.index < a_rhs.index;
			});

		if (root.contains("nodes") && root["nodes"].is_array()) {
			for (const auto& nodeRoot : root["nodes"]) {
				if (!nodeRoot.is_object()) {
					continue;
				}

				TopologyNode node;
				node.id = nodeRoot.value("id", "");
				node.index = nodeRoot.value("index", -1);
				node.role = nodeRoot.value("role", "");
				node.depth = nodeRoot.value("depth", 0);
				node.selectionTierId = nodeRoot.value("selectionTierId", "");
				node.selectionOrder = nodeRoot.value("selectionOrder", 0);
				node.displayName = nodeRoot.value("displayName", "");
				node.shortName = nodeRoot.value("shortName", "");
				node.description = nodeRoot.value("description", "");
				node.maxRank = nodeRoot.value("maxRank", 1);

				if (nodeRoot.contains("aliases") && nodeRoot["aliases"].is_array()) {
					for (const auto& aliasRoot : nodeRoot["aliases"]) {
						if (aliasRoot.is_string()) {
							node.aliases.push_back(aliasRoot.get<std::string>());
						}
					}
				}

				if (node.id.empty() || node.index < 0) {
					spdlog::warn("TopologyConfig: skipping invalid node entry");
					continue;
				}

				_nodes.push_back(std::move(node));
			}
		}

		std::sort(
			_nodes.begin(),
			_nodes.end(),
			[](const auto& a_lhs, const auto& a_rhs)
			{
				return a_lhs.index < a_rhs.index;
			});

		for (std::size_t i = 0; i < _nodes.size(); ++i) {
			const auto& node = _nodes[i];
			_nodeIndexToPosition[node.index] = i;
			_nodeIdToPosition[node.id] = i;
			if (!node.selectionTierId.empty()) {
				_selectionTierNodeIndices[node.selectionTierId].push_back(node.index);
			}
		}

		for (auto& [tierId, nodeIndices] : _selectionTierNodeIndices) {
			std::sort(
				nodeIndices.begin(),
				nodeIndices.end(),
				[this](const auto& a_lhs, const auto& a_rhs)
				{
					const auto* lhsNode = GetNodeByIndex(a_lhs);
					const auto* rhsNode = GetNodeByIndex(a_rhs);
					if (!lhsNode || !rhsNode) {
						return a_lhs < a_rhs;
					}
					if (lhsNode->selectionOrder == rhsNode->selectionOrder) {
						return lhsNode->index < rhsNode->index;
					}
					return lhsNode->selectionOrder < rhsNode->selectionOrder;
				});
		}

		if (_tree.nodeCount > 0 &&
			_tree.nodeCount != static_cast<std::int32_t>(_nodes.size())) {
			spdlog::warn(
				"TopologyConfig: tree nodeCount={} but parsed {} nodes",
				_tree.nodeCount,
				_nodes.size());
		}

		_sourcePath = kTopologyJsonPath;
		_loaded = true;

		spdlog::info(
			"TopologyConfig: loaded {} selection tiers and {} nodes from {}",
			_selectionTiers.size(),
			_nodes.size(),
			kTopologyJsonPath);
	}

	bool TopologyConfig::IsLoaded() const
	{
		return _loaded;
	}

	std::string_view TopologyConfig::GetSourcePath() const
	{
		return _sourcePath;
	}

	const TopologyTreeInfo& TopologyConfig::GetTree() const
	{
		return _tree;
	}

	const std::vector<TopologySelectionTier>& TopologyConfig::GetSelectionTiers() const
	{
		return _selectionTiers;
	}

	const std::vector<TopologyNode>& TopologyConfig::GetNodes() const
	{
		return _nodes;
	}

	const TopologySelectionTier* TopologyConfig::GetSelectionTierByOrdinal(std::int32_t a_ordinal) const
	{
		for (const auto& tier : _selectionTiers) {
			if (tier.index == a_ordinal) {
				return &tier;
			}
		}
		return nullptr;
	}

	const TopologyNode* TopologyConfig::GetNodeByIndex(std::int32_t a_nodeIndex) const
	{
		const auto it = _nodeIndexToPosition.find(a_nodeIndex);
		if (it == _nodeIndexToPosition.end()) {
			return nullptr;
		}
		return &_nodes[it->second];
	}

	const TopologyNode* TopologyConfig::GetNodeById(std::string_view a_nodeId) const
	{
		const auto it = _nodeIdToPosition.find(std::string(a_nodeId));
		if (it == _nodeIdToPosition.end()) {
			return nullptr;
		}
		return &_nodes[it->second];
	}

	const std::vector<std::int32_t>& TopologyConfig::GetNodeIndicesForSelectionTier(std::string_view a_tierId) const
	{
		const auto it = _selectionTierNodeIndices.find(std::string(a_tierId));
		if (it == _selectionTierNodeIndices.end()) {
			return kEmptyNodeIndices;
		}
		return it->second;
	}
}
