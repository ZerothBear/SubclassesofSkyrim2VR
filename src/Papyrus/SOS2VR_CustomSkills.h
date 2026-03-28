#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace Papyrus::SOS2VR_CustomSkills
{
	std::int32_t GetAPIVersion(RE::StaticFunctionTag*);
	bool IsTopologyLoaded(RE::StaticFunctionTag*);
	bool HasCurrentProgressSnapshot(RE::StaticFunctionTag*);
	void ClearCurrentProgressSnapshot(RE::StaticFunctionTag*);
	void OpenCustomSkillMenu(RE::StaticFunctionTag*, std::string asSkillId);
	bool GetTAAEnabled(RE::StaticFunctionTag*);
	void SetTAAEnabled(RE::StaticFunctionTag*, bool abEnabled);
	bool GetDisableTAAWhileTreeOpen(RE::StaticFunctionTag*);
	std::int32_t GetSelectionTierCount(RE::StaticFunctionTag*);
	std::string GetSelectionTierDisplayName(RE::StaticFunctionTag*, std::int32_t aiTierOrdinal);
	std::string GetSelectionTierSelectedNodeName(RE::StaticFunctionTag*, std::int32_t aiTierOrdinal);
	std::string GetSelectionTierSelectedNodeDescription(RE::StaticFunctionTag*, std::int32_t aiTierOrdinal);
	std::vector<std::string> GetSelectionTierSelectedNodeDescriptionLines(
		RE::StaticFunctionTag*,
		std::int32_t aiTierOrdinal,
		std::int32_t aiMaxLineLength,
		std::int32_t aiMaxLines);
	bool IsSelectionTierSelectedNodeEarned(RE::StaticFunctionTag*, std::int32_t aiTierOrdinal);
	std::int32_t GetCurrentPointsRemaining(RE::StaticFunctionTag*);
	std::int32_t GetCurrentPointsSpent(RE::StaticFunctionTag*);
	std::int32_t GetCurrentPointsReceived(RE::StaticFunctionTag*);
	std::int32_t GetCurrentBaselineRemainingPoints(RE::StaticFunctionTag*);
	std::int32_t GetCurrentActiveNodeCount(RE::StaticFunctionTag*);
	std::int32_t GetCurrentEarnedNodeCount(RE::StaticFunctionTag*);
	std::string GetCurrentSnapshotUpdatedAtUTC(RE::StaticFunctionTag*);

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
		std::int32_t aiNeighborExitSentinel);
	void SyncTreeProgress(
		RE::StaticFunctionTag*,
		RE::TESForm* akController,
		std::vector<std::int32_t> aiNodeRanks,
		std::int32_t aiPerkPoints);
	void ClearTreeSession(RE::StaticFunctionTag*, RE::TESForm* akController);
	std::int32_t GetNodeStateNative(RE::StaticFunctionTag*, RE::TESForm* akController, std::int32_t aiNodeIndex);
	bool IsNodeUnlockedNative(RE::StaticFunctionTag*, RE::TESForm* akController, std::int32_t aiNodeIndex);
	bool CanPurchaseNodeNative(RE::StaticFunctionTag*, RE::TESForm* akController, std::int32_t aiNodeIndex);
	std::int32_t ResolveNeighborSlotNative(
		RE::StaticFunctionTag*,
		RE::TESForm* akController,
		std::int32_t aiCurrentSlot,
		std::int32_t aiDirection);
	std::vector<std::int32_t> GetChildNodesNative(
		RE::StaticFunctionTag*,
		RE::TESForm* akController,
		std::int32_t aiParentIndex);

	bool RegisterFuncs(RE::BSScript::IVirtualMachine* a_vm);
}
