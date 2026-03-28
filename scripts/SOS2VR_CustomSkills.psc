Scriptname SOS2VR_CustomSkills Hidden

; Get the current Custom Skills API version.
; Current version: 5
int Function GetAPIVersion() global native

; Read-only MCM/topology helpers.
Bool Function IsTopologyLoaded() global native
Bool Function HasCurrentProgressSnapshot() global native
Function ClearCurrentProgressSnapshot() global native
Int Function GetSelectionTierCount() global native
String Function GetSelectionTierDisplayName(Int aiTierOrdinal) global native
String Function GetSelectionTierSelectedNodeName(Int aiTierOrdinal) global native
String Function GetSelectionTierSelectedNodeDescription(Int aiTierOrdinal) global native
String[] Function GetSelectionTierSelectedNodeDescriptionLines(Int aiTierOrdinal, Int aiMaxLineLength, Int aiMaxLines) global native
Bool Function IsSelectionTierSelectedNodeEarned(Int aiTierOrdinal) global native
Int Function GetCurrentPointsRemaining() global native
Int Function GetCurrentPointsSpent() global native
Int Function GetCurrentPointsReceived() global native
Int Function GetCurrentBaselineRemainingPoints() global native
Int Function GetCurrentActiveNodeCount() global native
Int Function GetCurrentEarnedNodeCount() global native
String Function GetCurrentSnapshotUpdatedAtUTC() global native

; Open the custom skill menu for the given skill or group.
Function OpenCustomSkillMenu(string asSkillId) global native

; Get current TAA state from bUseTAA:Display.
Bool Function GetTAAEnabled() global native

; Set TAA state (bUseTAA:Display).
Function SetTAAEnabled(Bool abEnabled) global native

; Read INI-driven tree behavior toggle ([Tree] DisableTAAWhileTreeOpen).
Bool Function GetDisableTAAWhileTreeOpen() global native

; Configure native tree-graph session for a controller instance.
Bool Function ConfigureTreeSession(Form akController, Bool abUseArrayFormat, Bool abUseNeighborNavigation, Int aiNodeCount, Int[] aiNodeMaxRanks, Int[] aiNodeUnlockRules, Int[] aiEdgeFromNode, Int[] aiEdgeToNode, Int[] aiNodeNavUp, Int[] aiNodeNavDown, Int[] aiNodeNavLeft, Int[] aiNodeNavRight, Int aiExitNeighborUp, Int aiExitNeighborDown, Int aiExitNeighborLeft, Int aiExitNeighborRight, Int aiNeighborExitSentinel) global native

; Sync dynamic progression state into the native session.
Function SyncTreeProgress(Form akController, Int[] aiNodeRanks, Int aiPerkPoints) global native

; Dispose native session for this controller instance.
Function ClearTreeSession(Form akController) global native

; Native graph query helpers.
Int Function GetNodeStateNative(Form akController, Int aiNodeIndex) global native
Bool Function IsNodeUnlockedNative(Form akController, Int aiNodeIndex) global native
Bool Function CanPurchaseNodeNative(Form akController, Int aiNodeIndex) global native
Int Function ResolveNeighborSlotNative(Form akController, Int aiCurrentSlot, Int aiDirection) global native
Int[] Function GetChildNodesNative(Form akController, Int aiParentIndex) global native
