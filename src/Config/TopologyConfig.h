#pragma once

#include <cstdint>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace Config
{
	struct TopologyTreeInfo
	{
		std::string id;
		std::string displayName;
		std::string menuName;
		std::string pluginName;
		std::string rootNodeId;
		std::int32_t nodeCount{ 0 };
	};

	struct TopologySelectionTier
	{
		std::string id;
		std::int32_t index{ 0 };
		std::string displayName;
		std::string settingId;
		bool allowNone{ true };
	};

	struct TopologyNode
	{
		std::string id;
		std::int32_t index{ -1 };
		std::string role;
		std::int32_t depth{ 0 };
		std::string selectionTierId;
		std::int32_t selectionOrder{ 0 };
		std::string displayName;
		std::string shortName;
		std::string description;
		std::int32_t maxRank{ 1 };
		std::vector<std::string> aliases;
	};

	class TopologyConfig
	{
	public:
		static TopologyConfig& GetSingleton();

		void Load();
		[[nodiscard]] bool IsLoaded() const;
		[[nodiscard]] std::string_view GetSourcePath() const;
		[[nodiscard]] const TopologyTreeInfo& GetTree() const;
		[[nodiscard]] const std::vector<TopologySelectionTier>& GetSelectionTiers() const;
		[[nodiscard]] const std::vector<TopologyNode>& GetNodes() const;
		[[nodiscard]] const TopologySelectionTier* GetSelectionTierByOrdinal(std::int32_t a_ordinal) const;
		[[nodiscard]] const TopologyNode* GetNodeByIndex(std::int32_t a_nodeIndex) const;
		[[nodiscard]] const TopologyNode* GetNodeById(std::string_view a_nodeId) const;
		[[nodiscard]] const std::vector<std::int32_t>& GetNodeIndicesForSelectionTier(std::string_view a_tierId) const;

	private:
		TopologyConfig() = default;

		bool _loaded{ false };
		std::string _sourcePath;
		TopologyTreeInfo _tree;
		std::vector<TopologySelectionTier> _selectionTiers;
		std::vector<TopologyNode> _nodes;
		std::unordered_map<std::int32_t, std::size_t> _nodeIndexToPosition;
		std::unordered_map<std::string, std::size_t> _nodeIdToPosition;
		std::unordered_map<std::string, std::vector<std::int32_t>> _selectionTierNodeIndices;
	};
}
