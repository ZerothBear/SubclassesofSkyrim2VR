
Scriptname SOS2VR_PerkNodeController extends ObjectReference

; Legacy layout (v1)
ObjectReference Property Node0PositionRef Auto
ObjectReference Property Node1PositionRef Auto
ObjectReference Property Node2PositionRef Auto
ObjectReference Property Line0PositionRef Auto
ObjectReference Property Line1PositionRef Auto
ObjectReference Property ExitPositionRef Auto

; Visual templates
Activator Property NodeLockedTemplate Auto
Activator Property NodeAvailableTemplate Auto
Activator Property NodePurchasedTemplate Auto
Activator Property LineLockedTemplate Auto
Activator Property LineUnlockedTemplate Auto
Bool Property CollapseUnusedBranchesAfterCommit = true Auto
Float Property LockedLineScaleMultiplier = 0.75 Auto
Float Property AvailableLineScaleMultiplier = 0.9 Auto
Float Property CommittedLineScaleMultiplier = 1.0 Auto
Float Property UnlockTransitionSettleSeconds = 0.45 Auto
Activator Property ExitTemplate Auto
Activator Property NodeClickProxyTemplate Auto
Activator Property ExitClickProxyTemplate Auto

; Progression globals
GlobalVariable Property PerkPointsGlobal Auto
GlobalVariable Property Node0RankGlobal Auto
GlobalVariable Property Node0MaxRankGlobal Auto
GlobalVariable Property Node1RankGlobal Auto
GlobalVariable Property Node1MaxRankGlobal Auto
GlobalVariable Property Node2RankGlobal Auto
GlobalVariable Property Node2MaxRankGlobal Auto

; Messages
Message Property Node0DescriptionMessage Auto
Message Property Node1DescriptionMessage Auto
Message Property Node2DescriptionMessage Auto
Message Property SkillDescriptionMessage Auto
Message Property LockedMessage Auto
Message Property ConfirmUnlockMessage Auto
Message Property ExitMessage Auto
String Property Node0DisplayName = "Node 0" Auto
String Property Node1DisplayName = "Node 1" Auto
String Property Node2DisplayName = "Node 2" Auto
String Property ExitDisplayName = "Exit" Auto
String[] Property NodeDisplayNames Auto
Bool Property EnableWorldNodeLabels = false Auto
ObjectReference[] Property NodeLabelPositionRefs Auto
Activator[] Property NodeLabelTemplates Auto
Bool Property EnableWorldPerkPointsDisplay = false Auto
ObjectReference Property PerkPointsDisplayPositionRef Auto
Activator[] Property PerkPointsDisplayTemplates Auto
Bool Property ClampPerkPointsTemplateIndex = true Auto
Bool Property ShowFocusStatusNotification = true Auto
Bool Property ShowPerkPointsInFocusStatus = true Auto

; Perks
Perk Property Node0Perk Auto
Perk Property Node1Perk Auto
Perk Property Node2Perk Auto
Bool Property SyncPerksOnInit = true Auto
Bool Property RemovePerksWhenUnpurchased = true Auto

; Branch-capable format (v2)
Bool Property UseArrayFormat = false Auto
Bool Property StrictArrayValidation = true Auto
Bool Property UseNeighborNavigation = true Auto
Bool Property UseNativeTreeSession = true Auto
Bool Property UsePersistentPool = true Auto
Bool Property RefreshFullVisualsOnWarmOpen = false Auto

Int Property NodeCount = 0 Auto
ObjectReference[] Property NodePositionRefs Auto
GlobalVariable[] Property NodeRankGlobals Auto
Int[] Property NodeMaxRanks Auto
Message[] Property NodeDescriptionMessages Auto
Perk[] Property NodePerks Auto
Int[] Property NodeUnlockRules Auto ; 0=root, 1=all parents, 2=any parent

Int[] Property NodeNavUp Auto
Int[] Property NodeNavDown Auto
Int[] Property NodeNavLeft Auto
Int[] Property NodeNavRight Auto

Int Property EdgeCount = 0 Auto
Int[] Property EdgeFromNode Auto
Int[] Property EdgeToNode Auto
ObjectReference[] Property EdgeLinePositionRefs Auto

Int Property ExitNeighborUp = -1 Auto
Int Property ExitNeighborDown = -1 Auto
Int Property ExitNeighborLeft = -1 Auto
Int Property ExitNeighborRight = -1 Auto
Int Property NeighborExitSentinel = -2 Auto

; Runtime
SOS2VR_PerkTreeManager Property Manager Auto Hidden
String Property SkillId = "" Auto Hidden
ObjectReference Property Node0Ref Auto Hidden
ObjectReference Property Node1Ref Auto Hidden
ObjectReference Property Node2Ref Auto Hidden
ObjectReference Property Line0Ref Auto Hidden
ObjectReference Property Line1Ref Auto Hidden
ObjectReference Property ExitRef Auto Hidden
ObjectReference Property Node0ProxyRef Auto Hidden
ObjectReference Property Node1ProxyRef Auto Hidden
ObjectReference Property Node2ProxyRef Auto Hidden
ObjectReference Property ExitProxyRef Auto Hidden
ObjectReference Property PerkPointsDisplayRef Auto Hidden
Bool Property IsReady = false Auto Hidden
Bool Property IsTearingDown = false Auto Hidden
Bool Property NativeTreeSessionReady = false Auto Hidden
Bool Property HasBuiltPersistentTree = false Auto Hidden
Bool Property IsInStandby = false Auto Hidden
Float Property FallbackDistanceWeight = 0.02 Auto
Bool Property UseClickProxies = false Auto
Float Property ClickProxyScaleMultiplier = 1.0 Auto

; Runtime buffers for array mode
ObjectReference[] Property DynamicNodeRefs Auto Hidden
ObjectReference[] Property DynamicNodeProxyRefs Auto Hidden
ObjectReference[] Property DynamicEdgeLineRefs Auto Hidden
ObjectReference[] Property DynamicNodeLabelRefs Auto Hidden
Float[] Property DynamicNodeBaseScales Auto Hidden

; Focus and input
Int Property FocusedNodeSlot = -1 Auto Hidden
Bool Property InputRegistered = false Auto Hidden
Float Property LastNavTime = 0.0 Auto Hidden
Float Property NavDebounceSeconds = 0.35 Auto
Float Property NavPollInterval = 0.1 Auto
Float Property FocusScaleMultiplier = 2.0 Auto
EffectShader Property FocusShader Auto
Float Property Node0BaseScale = 1.0 Auto Hidden
Float Property Node1BaseScale = 1.0 Auto Hidden
Float Property Node2BaseScale = 1.0 Auto Hidden
Float Property ExitBaseScale = 1.0 Auto Hidden

; Diagnostics
Int Property ThumbstickForwardKey = -1 Auto Hidden
Int Property ThumbstickBackKey = -1 Auto Hidden
Bool Property ThumbstickKeysDiscovered = false Auto Hidden
Int Property DiagPollCount = 0 Auto Hidden

Function AssignManager(SOS2VR_PerkTreeManager akManager, String asSkillId)
	Manager = akManager
	SkillId = asSkillId
EndFunction

Function InitializeTree()
	InitializeTreeInternal(true)
EndFunction

Function InitializeTreeForPrewarm()
	InitializeTreeInternal(false)
EndFunction

Function PrewarmTreeSession(SOS2VR_PerkTreeManager akManager, String asSkillId)
	AssignManager(akManager, asSkillId)

	if !HasBuiltPersistentTree
		Debug.Trace("[CSFVR] PrewarmTreeSession: building pooled tree")
		InitializeTreeForPrewarm()
	endif

	SyncNativeTreeProgress()
	BuildPerkPointsDisplay()
	if SyncPerksOnInit
		SyncPlayerPerksFromGlobals()
	endif

	EnterStandbyMode()
EndFunction

Function OpenTreeSession(SOS2VR_PerkTreeManager akManager, String asSkillId)
	AssignManager(akManager, asSkillId)

	if IsTearingDown
		return
	endif

	if !HasUsableWarmPool()
		Debug.Trace("[CSFVR] OpenTreeSession: no warm pool, building tree now")
		InitializeTreeInternal(true)
		return
	endif

	Debug.Trace("[CSFVR] OpenTreeSession: reusing pooled tree")
	self.EnableNoWait()

	if !PrepareWarmOpenRuntimeState()
		Debug.Trace("[CSFVR] OpenTreeSession: pooled runtime invalid, rebuilding tree")
		HasBuiltPersistentTree = false
		InitializeTreeInternal(true)
		return
	endif

	if RefreshFullVisualsOnWarmOpen
		RefreshVisuals()
	else
		BuildPerkPointsDisplay()
	endif

	if SyncPerksOnInit
		SyncPlayerPerksFromGlobals()
	endif

	IsInStandby = false
	IsReady = true
	StartNavigation()
EndFunction

Function EnterStandbyMode()
	if IsTearingDown
		return
	endif

	StopNavigation()
	ShutdownNativeTreeSession()
	IsReady = false
	IsInStandby = true
	Manager = None
	self.DisableNoWait()
EndFunction

Function InitializeTreeInternal(Bool abStartNavigation)
	Debug.Trace("[CSFVR] Controller.InitializeTree called")
	if IsTearingDown || IsReady
		return
	endif

	EnsureRuntimeBuffers()
	if UseArrayFormat && StrictArrayValidation
		if !ValidateArrayConfig()
			Debug.Trace("[CSFVR] ERROR: Invalid array tree configuration")
			return
		endif
	endif

	Debug.Trace("[CSFVR]   NodeClickProxyTemplate = " + NodeClickProxyTemplate)
	Debug.Trace("[CSFVR]   ExitClickProxyTemplate = " + ExitClickProxyTemplate)
	Debug.Trace("[CSFVR]   PerkPointsGlobal = " + PerkPointsGlobal)

	InitializeNativeTreeSession()
	SyncNativeTreeProgress()

	BuildLine()
	BuildAllNodes()
	BuildAllNodeLabels()
	BuildPerkPointsDisplay()
	BuildExitNode()
	IsReady = true
	HasBuiltPersistentTree = true
	IsInStandby = false

	if SyncPerksOnInit
		SyncPlayerPerksFromGlobals()
	endif

	Debug.Trace("[CSFVR] Controller.InitializeTree complete! nodeCount=" + GetTreeNodeCount() + " edgeCount=" + GetTreeEdgeCount())
	if abStartNavigation
		StartNavigation()
	endif
EndFunction

Bool Function InitializeNativeTreeSession()
	NativeTreeSessionReady = false

	if !UseNativeTreeSession
		return false
	endif

	Int nodeTotal = GetTreeNodeCount()
	if nodeTotal <= 0
		return false
	endif

	Int[] maxRankSnapshot = BuildNodeMaxRankSnapshot(nodeTotal)
	Int[] unlockRuleSnapshot = BuildNodeUnlockRuleSnapshot(nodeTotal)

	NativeTreeSessionReady = SOS2VR_CustomSkills.ConfigureTreeSession( \
		self, \
		UseArrayFormat, \
		UseNeighborNavigation, \
		nodeTotal, \
		maxRankSnapshot, \
		unlockRuleSnapshot, \
		EdgeFromNode, \
		EdgeToNode, \
		NodeNavUp, \
		NodeNavDown, \
		NodeNavLeft, \
		NodeNavRight, \
		ExitNeighborUp, \
		ExitNeighborDown, \
		ExitNeighborLeft, \
		ExitNeighborRight, \
		NeighborExitSentinel)

	if !NativeTreeSessionReady
		Debug.Trace("[CSFVR] WARNING: Native tree session unavailable, falling back to Papyrus graph evaluation")
	endif

	return NativeTreeSessionReady
EndFunction

Bool Function RefreshStatusSnapshot()
	if IsTearingDown
		return false
	endif

	if !HasBuiltPersistentTree
		return false
	endif

	EnsureRuntimeBuffers()
	if UseArrayFormat && StrictArrayValidation
		if !ValidateArrayConfig()
			Debug.Trace("[CSFVR] ERROR: Invalid array tree configuration during status refresh")
			return false
		endif
	endif

	Bool hadNativeSession = NativeTreeSessionReady
	if !hadNativeSession
		if !InitializeNativeTreeSession()
			return false
		endif
	endif

	SyncNativeTreeProgress()

	if !hadNativeSession
		ShutdownNativeTreeSession()
	endif

	return true
EndFunction

Int[] Function BuildNodeMaxRankSnapshot(Int aiNodeTotal)
	Int[] maxRanks = new Int[128]

	Int i = 0
	while i < aiNodeTotal
		maxRanks[i] = GetNodeMaxRank(i)
		i += 1
	endwhile

	return maxRanks
EndFunction

Int[] Function BuildNodeUnlockRuleSnapshot(Int aiNodeTotal)
	Int[] unlockRules = new Int[128]

	Int i = 0
	while i < aiNodeTotal
		unlockRules[i] = GetNodeUnlockRule(i)
		i += 1
	endwhile

	return unlockRules
EndFunction

Function SyncNativeTreeProgress()
	if !NativeTreeSessionReady
		return
	endif

	Int nodeTotal = GetTreeNodeCount()
	if nodeTotal <= 0
		return
	endif

	Int[] nodeRanks = new Int[128]
	Int i = 0
	while i < nodeTotal
		nodeRanks[i] = GetNodeRank(i)
		i += 1
	endwhile

	SOS2VR_CustomSkills.SyncTreeProgress(self, nodeRanks, GetCurrentPerkPoints())
EndFunction

Function ShutdownNativeTreeSession()
	if NativeTreeSessionReady
		SOS2VR_CustomSkills.ClearTreeSession(self)
	endif
	NativeTreeSessionReady = false
EndFunction

Bool Function HasUsableWarmPool()
	if !HasBuiltPersistentTree
		return false
	endif

	Int nodeTotal = GetTreeNodeCount()
	if nodeTotal <= 0
		return false
	endif

	Int i = 0
	while i < nodeTotal
		if !GetNodeRuntimeRef(i)
			Debug.Trace("[CSFVR] WARNING: Warm pool missing node ref at index " + i)
			return false
		endif
		i += 1
	endwhile

	if !ExitRef
		Debug.Trace("[CSFVR] WARNING: Warm pool missing exit ref")
		return false
	endif

	return true
EndFunction

Bool Function PrepareWarmOpenRuntimeState()
	StopNavigation()
	IsReady = false
	IsInStandby = false

	EnsureRuntimeBuffers()
	if UseArrayFormat && StrictArrayValidation
		if !ValidateArrayConfig()
			Debug.Trace("[CSFVR] ERROR: Invalid array tree configuration during warm open")
			return false
		endif
	endif

	ShutdownNativeTreeSession()
	InitializeNativeTreeSession()
	SyncNativeTreeProgress()
	return true
EndFunction

Function RequestClose()
	if Manager
		Manager.RequestClose()
	endif
EndFunction

Function OnProxyActivated(Int aiNodeIndex, Bool abIsExitProxy, ObjectReference akActionRef)
	if IsTearingDown || !IsReady
		return
	endif

	Actor playerRef = akActionRef as Actor
	if !playerRef
		playerRef = Game.GetPlayer()
	endif

	if abIsExitProxy
		SOS2VR_PerkNode exitNode = ExitRef as SOS2VR_PerkNode
		if exitNode
			exitNode.ActivateFromController(playerRef)
		endif
		return
	endif

	SOS2VR_PerkNode node = GetNodeRuntimeRef(aiNodeIndex) as SOS2VR_PerkNode
	if node
		node.ActivateFromController(playerRef)
	endif
EndFunction

Function OnNodePurchased(Int aiNodeIndex)
	if IsTearingDown
		return
	endif

	ApplyNodePerkState(aiNodeIndex)
	SyncNativeTreeProgress()

	; Targeted refresh: rebuild only the node, labels, and branches affected by the purchase.
	BuildNode(aiNodeIndex)
	BuildNodeLabel(aiNodeIndex)
	RefreshIncomingEdgesToNode(aiNodeIndex)
	RefreshParentBranchEdges(aiNodeIndex)
	RebuildEdgesFromNode(aiNodeIndex)
	RebuildChildNodes(aiNodeIndex)
	BuildPerkPointsDisplay()

	if FocusedNodeSlot >= 0
		ApplyFocusVisual(FocusedNodeSlot)
		ShowFocusStatus(FocusedNodeSlot)
	endif
EndFunction

Function RefreshVisuals()
	SyncNativeTreeProgress()
	BuildLine()
	BuildAllNodes()
	BuildAllNodeLabels()
	BuildPerkPointsDisplay()

	if FocusedNodeSlot >= 0
		ApplyFocusVisual(FocusedNodeSlot)
	endif
EndFunction

Bool Function IsNodePurchased(Int aiNodeIndex)
	return GetNodeRank(aiNodeIndex) > 0
EndFunction

Bool Function IsNodeUnlocked(Int aiNodeIndex)
	if GetNodeRank(aiNodeIndex) > 0
		return true
	endif
	return IsNodeUnlockedByRule(aiNodeIndex)
EndFunction

Bool Function CanPurchaseNode(Int aiNodeIndex)
	if NativeTreeSessionReady
		return SOS2VR_CustomSkills.CanPurchaseNodeNative(self, aiNodeIndex)
	endif

	if !IsValidNodeIndex(aiNodeIndex)
		return false
	endif
	if GetNodeRank(aiNodeIndex) >= GetNodeMaxRank(aiNodeIndex)
		return false
	endif
	if PerkPointsGlobal && PerkPointsGlobal.GetValueInt() <= 0
		return false
	endif
	return IsNodeUnlockedByRule(aiNodeIndex)
EndFunction

Function TakeDown()
	Debug.Trace("[CSFVR] Controller.TakeDown called")
	if IsTearingDown
		return
	endif

	if UsePersistentPool
		Debug.Trace("[CSFVR] Controller.TakeDown: pooling enabled, entering standby")
		EnterStandbyMode()
		return
	endif

	IsTearingDown = true
	IsReady = false
	IsInStandby = false
	HasBuiltPersistentTree = false
	StopNavigation()
	ShutdownNativeTreeSession()

	Int nodeTotal = GetTreeNodeCount()
	Int i = 0
	while i < nodeTotal
		ClearNodeRef(i)
		i += 1
	endwhile
	ClearAllNodeLabels()
	ClearPerkPointsDisplay()

	if UseArrayFormat
		ClearAllEdgeLines()
	else
		DeleteRef(Line0Ref)
		DeleteRef(Line1Ref)
		Line0Ref = None
		Line1Ref = None
	endif

	if ExitRef
		SOS2VR_PerkNode exitNode = ExitRef as SOS2VR_PerkNode
		if exitNode
			exitNode.ClearRuntimeData()
		endif
		DeleteRef(ExitRef)
		ExitRef = None
	endif
	ClearExitProxy()

	Manager = None
	self.DisableNoWait()
	self.Delete()
EndFunction

Function BuildAllNodes()
	Int nodeTotal = GetTreeNodeCount()
	Int i = 0
	while i < nodeTotal
		BuildNode(i)
		i += 1
	endwhile
EndFunction

Function BuildAllNodeLabels()
	if !EnableWorldNodeLabels
		ClearAllNodeLabels()
		return
	endif

	ClearAllNodeLabels()

	Int nodeTotal = GetTreeNodeCount()
	Int i = 0
	while i < nodeTotal
		BuildNodeLabel(i)
		i += 1
	endwhile
EndFunction

Function BuildNodeLabel(Int aiNodeIndex)
	ObjectReference oldLabelRef = GetNodeLabelRef(aiNodeIndex)
	if oldLabelRef
		DeleteRef(oldLabelRef)
		SetNodeLabelRef(aiNodeIndex, None)
	endif

	ObjectReference labelMarker = GetNodeLabelPositionRef(aiNodeIndex)
	Activator labelTemplate = GetNodeLabelTemplate(aiNodeIndex)
	if !labelMarker || !labelTemplate
		return
	endif

	ObjectReference labelRef = labelMarker.PlaceAtMe(labelTemplate, 1, true, false)
	if !labelRef
		return
	endif

	Float labelScale = labelMarker.GetScale()
	if labelScale <= 0.0
		labelScale = 1.0
	endif

	labelRef.SetScale(labelScale)
	labelRef.SetMotionType(4, true)
	labelRef.BlockActivation(true)
	labelRef.EnableNoWait()
	SetNodeLabelRef(aiNodeIndex, labelRef)
EndFunction

Function BuildPerkPointsDisplay()
	if !EnableWorldPerkPointsDisplay
		ClearPerkPointsDisplay()
		return
	endif
	if !PerkPointsDisplayPositionRef
		ClearPerkPointsDisplay()
		return
	endif

	Activator pointsTemplate = GetPerkPointsDisplayTemplate(GetCurrentPerkPoints())
	if !pointsTemplate
		ClearPerkPointsDisplay()
		return
	endif

	ClearPerkPointsDisplay()

	PerkPointsDisplayRef = PerkPointsDisplayPositionRef.PlaceAtMe(pointsTemplate, 1, true, false)
	if !PerkPointsDisplayRef
		return
	endif

	Float displayScale = PerkPointsDisplayPositionRef.GetScale()
	if displayScale <= 0.0
		displayScale = 1.0
	endif

	PerkPointsDisplayRef.SetScale(displayScale)
	PerkPointsDisplayRef.SetMotionType(4, true)
	PerkPointsDisplayRef.BlockActivation(true)
	PerkPointsDisplayRef.EnableNoWait()
EndFunction

Function ClearPerkPointsDisplay()
	DeleteRef(PerkPointsDisplayRef)
	PerkPointsDisplayRef = None
EndFunction

Activator Function GetPerkPointsDisplayTemplate(Int aiPerkPoints)
	Int templateCount = PerkPointsDisplayTemplates.Length
	if templateCount <= 0
		return None
	endif

	if aiPerkPoints < 0
		aiPerkPoints = 0
	endif

	if aiPerkPoints >= templateCount
		if !ClampPerkPointsTemplateIndex
			return None
		endif
		aiPerkPoints = templateCount - 1
	endif

	return PerkPointsDisplayTemplates[aiPerkPoints]
EndFunction

Function BuildNode(Int aiNodeIndex)
	Debug.Trace("[CSFVR] BuildNode(" + aiNodeIndex + ") called")

	ObjectReference nodeMarker = GetNodePositionRef(aiNodeIndex)
	if !nodeMarker
		Debug.Trace("[CSFVR] BuildNode(" + aiNodeIndex + "): position ref is None")
		return
	endif

	Int nodeState = GetNodeState(aiNodeIndex)
	Activator nodeTemplate = GetNodeTemplateForState(nodeState)
	if !nodeTemplate
		Debug.Trace("[CSFVR] BuildNode(" + aiNodeIndex + "): template is None")
		return
	endif

	ClearNodeRef(aiNodeIndex)

	ObjectReference newNodeRef = nodeMarker.PlaceAtMe(nodeTemplate, 1, true, false)
	if !newNodeRef
		Debug.Trace("[CSFVR] BuildNode(" + aiNodeIndex + "): PlaceAtMe returned None")
		return
	endif

	Float nodeScale = nodeMarker.GetScale()
	if nodeScale <= 0.0
		nodeScale = 1.0
	endif

	newNodeRef.SetScale(nodeScale)
	newNodeRef.SetMotionType(4, true)
	newNodeRef.BlockActivation(false)

	SOS2VR_PerkNode nodeScript = newNodeRef as SOS2VR_PerkNode
	if nodeScript
		nodeScript.InitializeNode( \
			self, \
			aiNodeIndex, \
			GetPrimaryParentIndex(aiNodeIndex), \
			GetNodeRankGlobal(aiNodeIndex), \
			GetNodeMaxRankGlobal(aiNodeIndex), \
			GetNodeMaxRank(aiNodeIndex), \
			PerkPointsGlobal, \
			GetNodeDescriptionMessage(aiNodeIndex), \
			SkillDescriptionMessage, \
			LockedMessage, \
			ConfirmUnlockMessage, \
			false)
	endif

	newNodeRef.EnableNoWait()
	SetNodeRuntimeRef(aiNodeIndex, newNodeRef)
	BuildNodeProxy(aiNodeIndex, nodeMarker)
EndFunction

; --- Line Animation Helpers ---
; The line NIF (CSF_intperkline01.nif) has NiControllerSequence states:
;   "Locked"          - idle dim state
;   "LockedFadeIn"    - fade in to locked
;   "LockedFadeOut"   - fade out from locked
;   "Unlock"          - animated transition locked -> unlocked
;   "Unlocked"        - idle bright state
;   "UnlockedFadeIn"  - fade in to unlocked
;   "UnlockedFadeOut" - fade out from unlocked

Function SetLineAnimationState(ObjectReference akLineRef, Bool abUnlocked)
	if !akLineRef
		return
	endif
	if abUnlocked
		akLineRef.PlayGamebryoAnimation("Unlocked", true)
	else
		akLineRef.PlayGamebryoAnimation("Locked", true)
	endif
EndFunction

Function PlayLineUnlockTransition(ObjectReference akLineRef)
	if akLineRef
		akLineRef.PlayGamebryoAnimation("Unlock", true)
	endif
EndFunction

Float Function ResolveLineBaseScale(ObjectReference akLineMarker)
	if akLineMarker
		Float markerScale = akLineMarker.GetScale()
		if markerScale > 0.0
			return markerScale
		endif
	endif
	return 1.0
EndFunction

Bool Function ParentHasPurchasedChild(Int aiParentNodeIndex)
	if !UseArrayFormat
		if aiParentNodeIndex == 0
			return IsNodePurchased(1)
		elseif aiParentNodeIndex == 1
			return IsNodePurchased(2)
		endif
		return false
	endif

	Int edgeTotal = GetTreeEdgeCount()
	Int i = 0
	while i < edgeTotal
		if GetEdgeFrom(i) == aiParentNodeIndex
			Int childIndex = GetEdgeTo(i)
			if IsValidNodeIndex(childIndex) && IsNodePurchased(childIndex)
				return true
			endif
		endif
		i += 1
	endwhile
	return false
EndFunction

Int Function GetConnectionVisualState(Int aiParentNodeIndex, Int aiChildNodeIndex)
	if !IsValidNodeIndex(aiParentNodeIndex) || !IsValidNodeIndex(aiChildNodeIndex)
		return 0
	endif

	if !IsNodePurchased(aiParentNodeIndex)
		return 0
	endif

	if IsNodePurchased(aiChildNodeIndex)
		return 2
	endif

	if CollapseUnusedBranchesAfterCommit && ParentHasPurchasedChild(aiParentNodeIndex)
		return 0
	endif

	return 1
EndFunction

Int Function GetEdgeVisualState(Int aiEdgeIndex)
	return GetConnectionVisualState(GetEdgeFrom(aiEdgeIndex), GetEdgeTo(aiEdgeIndex))
EndFunction

Function ApplyLineVisualState(ObjectReference akLineRef, Float afBaseScale, Int aiVisualState, Bool abPlayUnlockTransition)
	if !akLineRef
		return
	endif

	Float scaleMultiplier = LockedLineScaleMultiplier
	if aiVisualState == 2
		scaleMultiplier = CommittedLineScaleMultiplier
	elseif aiVisualState == 1
		scaleMultiplier = AvailableLineScaleMultiplier
	endif
	if scaleMultiplier <= 0.0
		scaleMultiplier = 1.0
	endif
	akLineRef.SetScale(afBaseScale * scaleMultiplier)

	if aiVisualState == 0
		SetLineAnimationState(akLineRef, false)
	elseif aiVisualState == 1
		if abPlayUnlockTransition
			PlayLineUnlockTransition(akLineRef)
		else
			SetLineAnimationState(akLineRef, true)
		endif
	else
		SetLineAnimationState(akLineRef, true)
	endif
EndFunction

Function RefreshEdgeLineStates()
	if UseArrayFormat
		Int edgeTotal = GetTreeEdgeCount()
		Int i = 0
		while i < edgeTotal
			ObjectReference lineRef = GetEdgeLineRef(i)
			if lineRef
				Float baseScale = ResolveLineBaseScale(GetEdgeLinePositionRef(i))
				ApplyLineVisualState(lineRef, baseScale, GetEdgeVisualState(i), false)
			endif
			i += 1
		endwhile
		return
	endif

	if Line0Ref
		ApplyLineVisualState(Line0Ref, ResolveLineBaseScale(Line0PositionRef), GetConnectionVisualState(0, 1), false)
	endif
	if Line1Ref
		ApplyLineVisualState(Line1Ref, ResolveLineBaseScale(Line1PositionRef), GetConnectionVisualState(1, 2), false)
	endif
EndFunction

Function BuildLine()
	if UseArrayFormat
		BuildBranchLines()
		return
	endif

	DeleteRef(Line0Ref)
	DeleteRef(Line1Ref)
	Line0Ref = None
	Line1Ref = None

	if !Line0PositionRef || !LineLockedTemplate
		return
	endif

	Line0Ref = Line0PositionRef.PlaceAtMe(LineLockedTemplate, 1, true, false)
	if Line0Ref
		Line0Ref.SetScale(ResolveLineBaseScale(Line0PositionRef))
		Line0Ref.SetMotionType(4, false)
		Line0Ref.EnableNoWait()
	endif

	if Line1PositionRef
		Line1Ref = Line1PositionRef.PlaceAtMe(LineLockedTemplate, 1, true, false)
		if Line1Ref
			Line1Ref.SetScale(ResolveLineBaseScale(Line1PositionRef))
			Line1Ref.SetMotionType(4, false)
			Line1Ref.EnableNoWait()
		endif
	endif

	RefreshEdgeLineStates()
EndFunction

Function BuildBranchLines()
	ClearAllEdgeLines()

	Int edgeTotal = GetTreeEdgeCount()
	Int i = 0
	while i < edgeTotal
		ObjectReference marker = GetEdgeLinePositionRef(i)
		if marker && LineLockedTemplate
			ObjectReference lineRef = marker.PlaceAtMe(LineLockedTemplate, 1, true, false)
			if lineRef
				lineRef.SetScale(ResolveLineBaseScale(marker))
				lineRef.SetMotionType(4, false)
				lineRef.EnableNoWait()
				SetEdgeLineRef(i, lineRef)
			endif
		endif
		i += 1
	endwhile

	RefreshEdgeLineStates()
EndFunction

Function RefreshConnectionVisualState(Int aiParentNodeIndex, Int aiChildNodeIndex, Bool abPlayUnlockTransition = false)
	if !UseArrayFormat
		ObjectReference lineRef = None
		ObjectReference lineMarker = None
		if aiParentNodeIndex == 0 && aiChildNodeIndex == 1
			lineRef = Line0Ref
			lineMarker = Line0PositionRef
		elseif aiParentNodeIndex == 1 && aiChildNodeIndex == 2
			lineRef = Line1Ref
			lineMarker = Line1PositionRef
		endif

		if lineRef
			Int visualStateLegacy = GetConnectionVisualState(aiParentNodeIndex, aiChildNodeIndex)
			ApplyLineVisualState(lineRef, ResolveLineBaseScale(lineMarker), visualStateLegacy, abPlayUnlockTransition && visualStateLegacy == 1)
		endif
		return
	endif

	Int edgeTotal = GetTreeEdgeCount()
	Int i = 0
	while i < edgeTotal
		if GetEdgeFrom(i) == aiParentNodeIndex && GetEdgeTo(i) == aiChildNodeIndex
			ObjectReference lineRefArray = GetEdgeLineRef(i)
			if lineRefArray
				Int visualState = GetEdgeVisualState(i)
				ApplyLineVisualState(lineRefArray, ResolveLineBaseScale(GetEdgeLinePositionRef(i)), visualState, abPlayUnlockTransition && visualState == 1)
			endif
			return
		endif
		i += 1
	endwhile
EndFunction

Function RefreshIncomingEdgesToNode(Int aiNodeIndex)
	if !UseArrayFormat
		if aiNodeIndex == 1
			RefreshConnectionVisualState(0, 1)
		elseif aiNodeIndex == 2
			RefreshConnectionVisualState(1, 2)
		endif
		return
	endif

	Int edgeTotal = GetTreeEdgeCount()
	Int i = 0
	while i < edgeTotal
		if GetEdgeTo(i) == aiNodeIndex
			RefreshConnectionVisualState(GetEdgeFrom(i), aiNodeIndex)
		endif
		i += 1
	endwhile
EndFunction

Function RefreshParentBranchEdges(Int aiNodeIndex)
	if !UseArrayFormat
		RefreshIncomingEdgesToNode(aiNodeIndex)
		return
	endif

	Int edgeTotal = GetTreeEdgeCount()
	Int i = 0
	while i < edgeTotal
		if GetEdgeTo(i) == aiNodeIndex
			Int parentIndex = GetEdgeFrom(i)
			Int branchIndex = 0
			while branchIndex < edgeTotal
				if GetEdgeFrom(branchIndex) == parentIndex
					RefreshConnectionVisualState(parentIndex, GetEdgeTo(branchIndex))
				endif
				branchIndex += 1
			endwhile
		endif
		i += 1
	endwhile
EndFunction

; Animate edges from a purchased node: play "Unlock" transition on newly available lines,
; then force-loop their idle state so they do not freeze on a static frame.
Function RebuildEdgesFromNode(Int aiNodeIndex)
	Bool playedUnlock = false

	if !UseArrayFormat
		if aiNodeIndex == 0 && Line0Ref
			playedUnlock = GetConnectionVisualState(0, 1) == 1
			RefreshConnectionVisualState(0, 1, playedUnlock)
		elseif aiNodeIndex == 1 && Line1Ref
			playedUnlock = GetConnectionVisualState(1, 2) == 1
			RefreshConnectionVisualState(1, 2, playedUnlock)
		endif

		if playedUnlock
			Float legacySettle = UnlockTransitionSettleSeconds
			if legacySettle > 0.0
				Utility.Wait(legacySettle)
			endif
		endif

		RefreshEdgeLineStates()
		return
	endif

	Int edgeTotal = GetTreeEdgeCount()
	Int i = 0
	while i < edgeTotal
		if GetEdgeFrom(i) == aiNodeIndex
			Int childIndex = GetEdgeTo(i)
			Bool shouldPlayUnlock = GetEdgeVisualState(i) == 1
			if shouldPlayUnlock
				playedUnlock = true
			endif
			RefreshConnectionVisualState(aiNodeIndex, childIndex, shouldPlayUnlock)
		endif
		i += 1
	endwhile

	if playedUnlock
		Float settle = UnlockTransitionSettleSeconds
		if settle > 0.0
			Utility.Wait(settle)
		endif
	endif

	RefreshEdgeLineStates()
EndFunction

; Find all direct children of the given node and rebuild them (their state
; may have changed from locked to available after the parent was purchased).
Function RebuildChildNodes(Int aiParentIndex)
	if NativeTreeSessionReady
		Int[] childNodes = SOS2VR_CustomSkills.GetChildNodesNative(self, aiParentIndex)
		Int childCount = childNodes.Length
		Int childCursor = 0
		while childCursor < childCount
			Int childIndexNative = childNodes[childCursor]
			if IsValidNodeIndex(childIndexNative)
				BuildNode(childIndexNative)
				BuildNodeLabel(childIndexNative)
			endif
			childCursor += 1
		endwhile
		return
	endif

	Int edgeTotal = GetTreeEdgeCount()
	Int i = 0
	while i < edgeTotal
		if GetEdgeFrom(i) == aiParentIndex
			Int childIndex = GetEdgeTo(i)
			if IsValidNodeIndex(childIndex)
				BuildNode(childIndex)
				BuildNodeLabel(childIndex)
			endif
		endif
		i += 1
	endwhile
EndFunction

Function BuildExitNode()
	if ExitRef
		SOS2VR_PerkNode oldExit = ExitRef as SOS2VR_PerkNode
		if oldExit
			oldExit.ClearRuntimeData()
		endif
		DeleteRef(ExitRef)
		ExitRef = None
	endif
	ClearExitProxy()

	if !ExitTemplate || !ExitPositionRef
		return
	endif

	ExitRef = ExitPositionRef.PlaceAtMe(ExitTemplate, 1, true, false)
	if !ExitRef
		return
	endif

	Float exitScale = ExitPositionRef.GetScale()
	if exitScale <= 0.0
		exitScale = 1.0
	endif
	ExitRef.SetScale(exitScale)
	ExitRef.SetMotionType(4, true)
	ExitRef.BlockActivation(false)

	SOS2VR_PerkNode exitNode = ExitRef as SOS2VR_PerkNode
	if exitNode
		exitNode.InitializeNode(self, -1, -1, None, None, 1, None, ExitMessage, None, None, None, true)
	endif

	ExitRef.EnableNoWait()
	BuildExitProxy(ExitPositionRef)
EndFunction
Function ClearNodeRef(Int aiNodeIndex)
	ObjectReference nodeRef = GetNodeRuntimeRef(aiNodeIndex)
	if nodeRef
		SOS2VR_PerkNode node = nodeRef as SOS2VR_PerkNode
		if node
			node.ClearRuntimeData()
		endif
		DeleteRef(nodeRef)
	endif

	SetNodeRuntimeRef(aiNodeIndex, None)
	ClearNodeProxy(aiNodeIndex)
EndFunction

Int Function GetNodeState(Int aiNodeIndex)
	if NativeTreeSessionReady
		return SOS2VR_CustomSkills.GetNodeStateNative(self, aiNodeIndex)
	endif

	if GetNodeRank(aiNodeIndex) > 0
		return 2
	endif
	if IsNodeUnlockedByRule(aiNodeIndex)
		return 1
	endif
	return 0
EndFunction

Int Function GetNodeRank(Int aiNodeIndex)
	GlobalVariable rankGlobal = GetNodeRankGlobal(aiNodeIndex)
	if rankGlobal
		return rankGlobal.GetValueInt()
	endif
	return 0
EndFunction

Int Function GetNodeMaxRank(Int aiNodeIndex)
	if UseArrayFormat
		if aiNodeIndex >= 0 && aiNodeIndex < NodeMaxRanks.Length
			Int maxRankFromArray = NodeMaxRanks[aiNodeIndex]
			if maxRankFromArray > 0
				return maxRankFromArray
			endif
		endif
		return 1
	endif

	GlobalVariable maxGlobal = GetNodeMaxRankGlobal(aiNodeIndex)
	if maxGlobal
		Int maxRank = maxGlobal.GetValueInt()
		if maxRank > 0
			return maxRank
		endif
	endif
	return 1
EndFunction

ObjectReference Function GetNodePositionRef(Int aiNodeIndex)
	if UseArrayFormat
		if aiNodeIndex >= 0 && aiNodeIndex < NodePositionRefs.Length
			return NodePositionRefs[aiNodeIndex]
		endif
		return None
	endif

	if aiNodeIndex == 0
		return Node0PositionRef
	elseif aiNodeIndex == 1
		return Node1PositionRef
	elseif aiNodeIndex == 2
		return Node2PositionRef
	endif
	return None
EndFunction

GlobalVariable Function GetNodeRankGlobal(Int aiNodeIndex)
	if UseArrayFormat
		if aiNodeIndex >= 0 && aiNodeIndex < NodeRankGlobals.Length
			return NodeRankGlobals[aiNodeIndex]
		endif
		return None
	endif

	if aiNodeIndex == 0
		return Node0RankGlobal
	elseif aiNodeIndex == 1
		return Node1RankGlobal
	elseif aiNodeIndex == 2
		return Node2RankGlobal
	endif
	return None
EndFunction

GlobalVariable Function GetNodeMaxRankGlobal(Int aiNodeIndex)
	if UseArrayFormat
		return None
	endif

	if aiNodeIndex == 0
		return Node0MaxRankGlobal
	elseif aiNodeIndex == 1
		return Node1MaxRankGlobal
	elseif aiNodeIndex == 2
		return Node2MaxRankGlobal
	endif
	return None
EndFunction

Message Function GetNodeDescriptionMessage(Int aiNodeIndex)
	if UseArrayFormat
		if aiNodeIndex >= 0 && aiNodeIndex < NodeDescriptionMessages.Length
			return NodeDescriptionMessages[aiNodeIndex]
		endif
		return None
	endif

	if aiNodeIndex == 0
		return Node0DescriptionMessage
	elseif aiNodeIndex == 1
		return Node1DescriptionMessage
	elseif aiNodeIndex == 2
		return Node2DescriptionMessage
	endif
	return None
EndFunction

Perk Function GetNodePerk(Int aiNodeIndex)
	if UseArrayFormat
		if aiNodeIndex >= 0 && aiNodeIndex < NodePerks.Length
			return NodePerks[aiNodeIndex]
		endif
		return None
	endif

	if aiNodeIndex == 0
		return Node0Perk
	elseif aiNodeIndex == 1
		return Node1Perk
	elseif aiNodeIndex == 2
		return Node2Perk
	endif
	return None
EndFunction

String Function GetNodeDisplayName(Int aiNodeIndex)
	if UseArrayFormat
		if aiNodeIndex >= 0 && aiNodeIndex < NodeDisplayNames.Length
			String configuredName = NodeDisplayNames[aiNodeIndex]
			if configuredName != ""
				return configuredName
			endif
		endif
	endif

	if aiNodeIndex == 0 && Node0DisplayName != ""
		return Node0DisplayName
	elseif aiNodeIndex == 1 && Node1DisplayName != ""
		return Node1DisplayName
	elseif aiNodeIndex == 2 && Node2DisplayName != ""
		return Node2DisplayName
	endif

	return "Node " + aiNodeIndex
EndFunction

Int Function GetCurrentPerkPoints()
	if PerkPointsGlobal
		return PerkPointsGlobal.GetValueInt()
	endif
	return 0
EndFunction

Function ShowFocusStatus(Int aiSlot)
	if !ShowFocusStatusNotification
		return
	endif

	Int nodeTotal = GetTreeNodeCount()
	String label = ""
	if aiSlot >= 0 && aiSlot < nodeTotal
		label = GetNodeDisplayName(aiSlot)
	elseif aiSlot == nodeTotal
		label = ExitDisplayName
	else
		return
	endif

	if label == ""
		if aiSlot == nodeTotal
			label = "Exit"
		else
			label = "Node " + aiSlot
		endif
	endif

	if ShowPerkPointsInFocusStatus
		Int points = GetCurrentPerkPoints()
		Debug.Notification(label + " | PP: " + points)
	else
		Debug.Notification(label)
	endif
EndFunction

Function ApplyNodePerkState(Int aiNodeIndex)
	Actor playerRef = Game.GetPlayer()
	if !playerRef
		return
	endif

	Perk nodePerk = GetNodePerk(aiNodeIndex)
	if !nodePerk
		return
	endif

	Bool shouldHavePerk = GetNodeRank(aiNodeIndex) > 0
	if shouldHavePerk
		if !playerRef.HasPerk(nodePerk)
			playerRef.AddPerk(nodePerk)
			Debug.Trace("[CSFVR] ApplyNodePerkState: granted perk for node " + aiNodeIndex + " -> " + nodePerk)
		endif
	elseif RemovePerksWhenUnpurchased
		if playerRef.HasPerk(nodePerk)
			playerRef.RemovePerk(nodePerk)
			Debug.Trace("[CSFVR] ApplyNodePerkState: removed perk for node " + aiNodeIndex + " -> " + nodePerk)
		endif
	endif
EndFunction

Function SyncPlayerPerksFromGlobals()
	Int nodeTotal = GetTreeNodeCount()
	Int i = 0
	while i < nodeTotal
		ApplyNodePerkState(i)
		i += 1
	endwhile
EndFunction

Activator Function GetNodeTemplateForState(Int aiState)
	if aiState == 2
		return NodePurchasedTemplate
	elseif aiState == 1
		return NodeAvailableTemplate
	endif
	return NodeLockedTemplate
EndFunction

Function BuildNodeProxy(Int aiNodeIndex, ObjectReference akNodeMarker)
	if !UseClickProxies || !akNodeMarker || !NodeClickProxyTemplate
		return
	endif

	ObjectReference proxyRef = akNodeMarker.PlaceAtMe(NodeClickProxyTemplate, 1, true, false)
	if !proxyRef
		return
	endif

	Float proxyScale = akNodeMarker.GetScale() * ClickProxyScaleMultiplier
	if proxyScale <= 0.0
		proxyScale = 1.0
	endif

	proxyRef.SetScale(proxyScale)
	proxyRef.SetMotionType(4, true)
	proxyRef.BlockActivation(false)

	SOS2VR_PerkClickProxy proxyScript = proxyRef as SOS2VR_PerkClickProxy
	if proxyScript
		proxyScript.AssignProxy(self, aiNodeIndex, false)
	endif

	proxyRef.EnableNoWait()
	SetNodeProxyRef(aiNodeIndex, proxyRef)
EndFunction

Function BuildExitProxy(ObjectReference akExitMarker)
	if !UseClickProxies || !akExitMarker
		return
	endif

	Activator proxyTemplate = ExitClickProxyTemplate
	if !proxyTemplate
		proxyTemplate = NodeClickProxyTemplate
	endif
	if !proxyTemplate
		return
	endif

	ExitProxyRef = akExitMarker.PlaceAtMe(proxyTemplate, 1, true, false)
	if !ExitProxyRef
		return
	endif

	Float proxyScale = akExitMarker.GetScale() * ClickProxyScaleMultiplier
	if proxyScale <= 0.0
		proxyScale = 1.0
	endif

	ExitProxyRef.SetScale(proxyScale)
	ExitProxyRef.SetMotionType(4, true)
	ExitProxyRef.BlockActivation(false)

	SOS2VR_PerkClickProxy proxyScript = ExitProxyRef as SOS2VR_PerkClickProxy
	if proxyScript
		proxyScript.AssignProxy(self, -1, true)
	endif

	ExitProxyRef.EnableNoWait()
EndFunction
Function ClearNodeProxy(Int aiNodeIndex)
	DeleteRef(GetNodeProxyRef(aiNodeIndex))
	SetNodeProxyRef(aiNodeIndex, None)
EndFunction

Function ClearExitProxy()
	DeleteRef(ExitProxyRef)
	ExitProxyRef = None
EndFunction

Function DeleteRef(ObjectReference akRef)
	if akRef
		akRef.DisableNoWait()
		akRef.Delete()
	endif
EndFunction

ObjectReference Function GetNodeRuntimeRef(Int aiNodeIndex)
	if UseArrayFormat
		if aiNodeIndex >= 0 && aiNodeIndex < DynamicNodeRefs.Length
			return DynamicNodeRefs[aiNodeIndex]
		endif
		return None
	endif

	if aiNodeIndex == 0
		return Node0Ref
	elseif aiNodeIndex == 1
		return Node1Ref
	elseif aiNodeIndex == 2
		return Node2Ref
	endif
	return None
EndFunction

Function SetNodeRuntimeRef(Int aiNodeIndex, ObjectReference akRef)
	if UseArrayFormat
		if aiNodeIndex >= 0 && aiNodeIndex < DynamicNodeRefs.Length
			DynamicNodeRefs[aiNodeIndex] = akRef
		endif
	endif

	if aiNodeIndex == 0
		Node0Ref = akRef
	elseif aiNodeIndex == 1
		Node1Ref = akRef
	elseif aiNodeIndex == 2
		Node2Ref = akRef
	endif
EndFunction

ObjectReference Function GetNodeProxyRef(Int aiNodeIndex)
	if UseArrayFormat
		if aiNodeIndex >= 0 && aiNodeIndex < DynamicNodeProxyRefs.Length
			return DynamicNodeProxyRefs[aiNodeIndex]
		endif
		return None
	endif

	if aiNodeIndex == 0
		return Node0ProxyRef
	elseif aiNodeIndex == 1
		return Node1ProxyRef
	elseif aiNodeIndex == 2
		return Node2ProxyRef
	endif
	return None
EndFunction

Function SetNodeProxyRef(Int aiNodeIndex, ObjectReference akRef)
	if UseArrayFormat
		if aiNodeIndex >= 0 && aiNodeIndex < DynamicNodeProxyRefs.Length
			DynamicNodeProxyRefs[aiNodeIndex] = akRef
		endif
	endif

	if aiNodeIndex == 0
		Node0ProxyRef = akRef
	elseif aiNodeIndex == 1
		Node1ProxyRef = akRef
	elseif aiNodeIndex == 2
		Node2ProxyRef = akRef
	endif
EndFunction

Function SetEdgeLineRef(Int aiEdgeIndex, ObjectReference akRef)
	if aiEdgeIndex >= 0 && aiEdgeIndex < DynamicEdgeLineRefs.Length
		DynamicEdgeLineRefs[aiEdgeIndex] = akRef
	endif
EndFunction

ObjectReference Function GetEdgeLineRef(Int aiEdgeIndex)
	if aiEdgeIndex >= 0 && aiEdgeIndex < DynamicEdgeLineRefs.Length
		return DynamicEdgeLineRefs[aiEdgeIndex]
	endif
	return None
EndFunction

ObjectReference Function GetNodeLabelRef(Int aiNodeIndex)
	if aiNodeIndex >= 0 && aiNodeIndex < DynamicNodeLabelRefs.Length
		return DynamicNodeLabelRefs[aiNodeIndex]
	endif
	return None
EndFunction

Function SetNodeLabelRef(Int aiNodeIndex, ObjectReference akRef)
	if aiNodeIndex >= 0 && aiNodeIndex < DynamicNodeLabelRefs.Length
		DynamicNodeLabelRefs[aiNodeIndex] = akRef
	endif
EndFunction

Function ClearAllNodeLabels()
	if DynamicNodeLabelRefs.Length <= 0
		return
	endif

	Int i = 0
	while i < DynamicNodeLabelRefs.Length
		if DynamicNodeLabelRefs[i]
			DeleteRef(DynamicNodeLabelRefs[i])
			DynamicNodeLabelRefs[i] = None
		endif
		i += 1
	endwhile
EndFunction

Function ClearAllEdgeLines()
	if DynamicEdgeLineRefs.Length <= 0
		return
	endif

	Int i = 0
	while i < DynamicEdgeLineRefs.Length
		if DynamicEdgeLineRefs[i]
			DeleteRef(DynamicEdgeLineRefs[i])
			DynamicEdgeLineRefs[i] = None
		endif
		i += 1
	endwhile
EndFunction

Function EnsureRuntimeBuffers()
	if DynamicNodeRefs.Length <= 0
		DynamicNodeRefs = new ObjectReference[128]
	endif
	if DynamicNodeProxyRefs.Length <= 0
		DynamicNodeProxyRefs = new ObjectReference[128]
	endif
	if DynamicEdgeLineRefs.Length <= 0
		DynamicEdgeLineRefs = new ObjectReference[128]
	endif
	if DynamicNodeLabelRefs.Length <= 0
		DynamicNodeLabelRefs = new ObjectReference[128]
	endif
	if DynamicNodeBaseScales.Length <= 0
		DynamicNodeBaseScales = new Float[128]
	endif
EndFunction

Bool Function ValidateArrayConfig()
	if !UseArrayFormat
		return true
	endif

	Int nodeTotal = GetTreeNodeCount()
	if nodeTotal <= 0 || nodeTotal > 128
		Debug.Trace("[CSFVR] CONFIG ERROR: invalid NodeCount " + nodeTotal)
		return false
	endif

	if NodePositionRefs.Length < nodeTotal
		Debug.Trace("[CSFVR] CONFIG ERROR: NodePositionRefs too short")
		return false
	endif
	if NodeRankGlobals.Length < nodeTotal
		Debug.Trace("[CSFVR] CONFIG ERROR: NodeRankGlobals too short")
		return false
	endif
	if NodeMaxRanks.Length < nodeTotal
		Debug.Trace("[CSFVR] CONFIG ERROR: NodeMaxRanks too short")
		return false
	endif

	Int nodeMaxRankIndex = 0
	while nodeMaxRankIndex < nodeTotal
		if NodeMaxRanks[nodeMaxRankIndex] <= 0
			Debug.Trace("[CSFVR] CONFIG ERROR: NodeMaxRanks[" + nodeMaxRankIndex + "] must be > 0")
			return false
		endif
		nodeMaxRankIndex += 1
	endwhile

	if NodeDescriptionMessages.Length > 0 && NodeDescriptionMessages.Length < nodeTotal
		Debug.Trace("[CSFVR] CONFIG ERROR: NodeDescriptionMessages too short")
		return false
	endif
	if NodePerks.Length > 0 && NodePerks.Length < nodeTotal
		Debug.Trace("[CSFVR] CONFIG ERROR: NodePerks too short")
		return false
	endif
	if NodeUnlockRules.Length > 0 && NodeUnlockRules.Length < nodeTotal
		Debug.Trace("[CSFVR] CONFIG ERROR: NodeUnlockRules too short")
		return false
	endif
	if EnableWorldNodeLabels
		if NodeLabelPositionRefs.Length < nodeTotal
			Debug.Trace("[CSFVR] CONFIG ERROR: NodeLabelPositionRefs too short")
			return false
		endif
		if NodeLabelTemplates.Length < nodeTotal
			Debug.Trace("[CSFVR] CONFIG ERROR: NodeLabelTemplates too short")
			return false
		endif

		Int nodeLabelIndex = 0
		while nodeLabelIndex < nodeTotal
			if NodeLabelPositionRefs[nodeLabelIndex] == None || NodeLabelTemplates[nodeLabelIndex] == None
				Debug.Trace("[CSFVR] CONFIG ERROR: invalid node label entry at index " + nodeLabelIndex)
				return false
			endif
			nodeLabelIndex += 1
		endwhile
	endif
	if EnableWorldPerkPointsDisplay
		if !PerkPointsDisplayPositionRef
			Debug.Trace("[CSFVR] CONFIG ERROR: PerkPointsDisplayPositionRef is None")
			return false
		endif
		if PerkPointsDisplayTemplates.Length <= 0
			Debug.Trace("[CSFVR] CONFIG ERROR: PerkPointsDisplayTemplates is empty")
			return false
		endif

		Int pointsTemplateIndex = 0
		while pointsTemplateIndex < PerkPointsDisplayTemplates.Length
			if PerkPointsDisplayTemplates[pointsTemplateIndex] == None
				Debug.Trace("[CSFVR] CONFIG ERROR: PerkPointsDisplayTemplates[" + pointsTemplateIndex + "] is None")
				return false
			endif
			pointsTemplateIndex += 1
		endwhile
	endif
	if UseNeighborNavigation
		if !ValidateNeighborArray("NodeNavUp", NodeNavUp, nodeTotal)
			return false
		endif
		if !ValidateNeighborArray("NodeNavDown", NodeNavDown, nodeTotal)
			return false
		endif
		if !ValidateNeighborArray("NodeNavLeft", NodeNavLeft, nodeTotal)
			return false
		endif
		if !ValidateNeighborArray("NodeNavRight", NodeNavRight, nodeTotal)
			return false
		endif
		if !ValidateExitNeighbor("ExitNeighborUp", ExitNeighborUp)
			return false
		endif
		if !ValidateExitNeighbor("ExitNeighborDown", ExitNeighborDown)
			return false
		endif
		if !ValidateExitNeighbor("ExitNeighborLeft", ExitNeighborLeft)
			return false
		endif
		if !ValidateExitNeighbor("ExitNeighborRight", ExitNeighborRight)
			return false
		endif
	endif

	Int edgeTotal = GetTreeEdgeCount()
	if edgeTotal < 0 || edgeTotal > 128
		Debug.Trace("[CSFVR] CONFIG ERROR: invalid EdgeCount " + edgeTotal)
		return false
	endif

	if edgeTotal > 0
		if EdgeFromNode.Length < edgeTotal
			Debug.Trace("[CSFVR] CONFIG ERROR: EdgeFromNode too short")
			return false
		endif
		if EdgeToNode.Length < edgeTotal
			Debug.Trace("[CSFVR] CONFIG ERROR: EdgeToNode too short")
			return false
		endif
		if EdgeLinePositionRefs.Length < edgeTotal
			Debug.Trace("[CSFVR] CONFIG ERROR: EdgeLinePositionRefs too short")
			return false
		endif

		Int i = 0
		while i < edgeTotal
			if !IsValidNodeIndex(EdgeFromNode[i]) || !IsValidNodeIndex(EdgeToNode[i]) || EdgeLinePositionRefs[i] == None
				Debug.Trace("[CSFVR] CONFIG ERROR: invalid edge at index " + i)
				return false
			endif
			i += 1
		endwhile
	endif

	return true
EndFunction

Int Function GetTreeNodeCount()
	if !UseArrayFormat
		return 3
	endif

	Int resolved = NodeCount
	if resolved <= 0
		if NodePositionRefs.Length > 0
			resolved = NodePositionRefs.Length
		else
			resolved = 0
		endif
	endif
	if resolved < 0
		resolved = 0
	endif
	return resolved
EndFunction

Int Function GetTreeEdgeCount()
	if !UseArrayFormat
		return 0
	endif

	Int resolved = EdgeCount
	if resolved <= 0
		if EdgeFromNode.Length > 0
			resolved = EdgeFromNode.Length
		elseif EdgeToNode.Length > 0
			resolved = EdgeToNode.Length
		elseif EdgeLinePositionRefs.Length > 0
			resolved = EdgeLinePositionRefs.Length
		else
			resolved = 0
		endif
	endif
	if resolved < 0
		resolved = 0
	endif
	return resolved
EndFunction

Bool Function IsValidNodeIndex(Int aiNodeIndex)
	return aiNodeIndex >= 0 && aiNodeIndex < GetTreeNodeCount()
EndFunction

Bool Function ValidateNeighborArray(String asLabel, Int[] aiArray, Int aiNodeTotal)
	if aiArray.Length > 0 && aiArray.Length < aiNodeTotal
		Debug.Trace("[CSFVR] CONFIG ERROR: " + asLabel + " too short")
		return false
	endif

	Int i = 0
	while i < aiArray.Length
		Int target = aiArray[i]
		if target != -1 && target != NeighborExitSentinel && !IsValidNodeIndex(target)
			Debug.Trace("[CSFVR] CONFIG ERROR: " + asLabel + "[" + i + "] invalid target " + target)
			return false
		endif
		i += 1
	endwhile
	return true
EndFunction

Bool Function ValidateExitNeighbor(String asLabel, Int aiTarget)
	if aiTarget != -1 && !IsValidNodeIndex(aiTarget)
		Debug.Trace("[CSFVR] CONFIG ERROR: " + asLabel + " invalid target " + aiTarget)
		return false
	endif
	return true
EndFunction
Int Function GetNodeUnlockRule(Int aiNodeIndex)
	if aiNodeIndex >= 0 && aiNodeIndex < NodeUnlockRules.Length
		Int rawRule = NodeUnlockRules[aiNodeIndex]
		if rawRule >= 0 && rawRule <= 2
			return rawRule
		endif
	endif
	if aiNodeIndex == 0
		return 0
	endif
	return 1
EndFunction

Bool Function IsNodeUnlockedByRule(Int aiNodeIndex)
	if NativeTreeSessionReady
		return SOS2VR_CustomSkills.IsNodeUnlockedNative(self, aiNodeIndex)
	endif

	if !IsValidNodeIndex(aiNodeIndex)
		return false
	endif

	if !UseArrayFormat
		if aiNodeIndex == 0
			return true
		endif
		if aiNodeIndex == 1 && IsNodePurchased(0)
			return true
		endif
		if aiNodeIndex == 2 && IsNodePurchased(1)
			return true
		endif
		return false
	endif

	Int unlockRule = GetNodeUnlockRule(aiNodeIndex)
	if unlockRule == 0
		return true
	endif

	Int edgeTotal = GetTreeEdgeCount()
	Int parentCount = 0
	Int purchasedParents = 0
	Int parentNode = -1
	Int i = 0
	while i < edgeTotal
		if GetEdgeTo(i) == aiNodeIndex
			parentNode = GetEdgeFrom(i)
			if IsValidNodeIndex(parentNode)
				parentCount += 1
				if IsNodePurchased(parentNode)
					purchasedParents += 1
				endif
			endif
		endif
		i += 1
	endwhile

	if parentCount <= 0
		return aiNodeIndex == 0
	endif

	if unlockRule == 2
		return purchasedParents > 0
	endif
	return purchasedParents == parentCount
EndFunction

Int Function GetPrimaryParentIndex(Int aiNodeIndex)
	if !UseArrayFormat
		if aiNodeIndex == 1
			return 0
		elseif aiNodeIndex == 2
			return 1
		endif
		return -1
	endif

	Int edgeTotal = GetTreeEdgeCount()
	Int parentNode = -1
	Int i = 0
	while i < edgeTotal
		if GetEdgeTo(i) == aiNodeIndex
			parentNode = GetEdgeFrom(i)
			if IsValidNodeIndex(parentNode)
				return parentNode
			endif
		endif
		i += 1
	endwhile
	return -1
EndFunction

Int Function GetEdgeFrom(Int aiEdgeIndex)
	if aiEdgeIndex >= 0 && aiEdgeIndex < EdgeFromNode.Length
		return EdgeFromNode[aiEdgeIndex]
	endif
	return -1
EndFunction

Int Function GetEdgeTo(Int aiEdgeIndex)
	if aiEdgeIndex >= 0 && aiEdgeIndex < EdgeToNode.Length
		return EdgeToNode[aiEdgeIndex]
	endif
	return -1
EndFunction

ObjectReference Function GetEdgeLinePositionRef(Int aiEdgeIndex)
	if aiEdgeIndex >= 0 && aiEdgeIndex < EdgeLinePositionRefs.Length
		return EdgeLinePositionRefs[aiEdgeIndex]
	endif
	return None
EndFunction

ObjectReference Function GetNodeLabelPositionRef(Int aiNodeIndex)
	if aiNodeIndex >= 0 && aiNodeIndex < NodeLabelPositionRefs.Length
		return NodeLabelPositionRefs[aiNodeIndex]
	endif
	return GetNodePositionRef(aiNodeIndex)
EndFunction

Activator Function GetNodeLabelTemplate(Int aiNodeIndex)
	if aiNodeIndex >= 0 && aiNodeIndex < NodeLabelTemplates.Length
		return NodeLabelTemplates[aiNodeIndex]
	endif
	return None
EndFunction

Int Function GetNodeDirectionalNeighbor(Int aiNodeIndex, Int aiDirection)
	if aiNodeIndex < 0
		return -1
	endif

	if aiDirection == 0
		if aiNodeIndex < NodeNavUp.Length
			return NodeNavUp[aiNodeIndex]
		endif
	elseif aiDirection == 1
		if aiNodeIndex < NodeNavDown.Length
			return NodeNavDown[aiNodeIndex]
		endif
	elseif aiDirection == 2
		if aiNodeIndex < NodeNavLeft.Length
			return NodeNavLeft[aiNodeIndex]
		endif
	elseif aiDirection == 3
		if aiNodeIndex < NodeNavRight.Length
			return NodeNavRight[aiNodeIndex]
		endif
	endif
	return -1
EndFunction

Int Function GetExitDirectionalNeighbor(Int aiDirection)
	if aiDirection == 0
		return ExitNeighborUp
	elseif aiDirection == 1
		return ExitNeighborDown
	elseif aiDirection == 2
		return ExitNeighborLeft
	elseif aiDirection == 3
		return ExitNeighborRight
	endif
	return -1
EndFunction

Int Function ResolveNeighborSlot(Int aiCurrentSlot, Int aiDirection)
	if NativeTreeSessionReady
		return SOS2VR_CustomSkills.ResolveNeighborSlotNative(self, aiCurrentSlot, aiDirection)
	endif

	if !UseArrayFormat || !UseNeighborNavigation
		return -1
	endif

	Int nodeTotal = GetTreeNodeCount()
	Int exitSlot = nodeTotal

	if aiCurrentSlot == exitSlot
		Int exitNeighbor = GetExitDirectionalNeighbor(aiDirection)
		if IsValidNodeIndex(exitNeighbor)
			return exitNeighbor
		endif
		return -1
	endif

	if !IsValidNodeIndex(aiCurrentSlot)
		return -1
	endif

	Int neighbor = GetNodeDirectionalNeighbor(aiCurrentSlot, aiDirection)
	if IsValidNodeIndex(neighbor)
		return neighbor
	endif
	if neighbor == NeighborExitSentinel
		return exitSlot
	endif
	return -1
EndFunction

Function SetNodeBaseScale(Int aiNodeIndex, Float afScale)
	if aiNodeIndex >= 0 && aiNodeIndex < DynamicNodeBaseScales.Length
		DynamicNodeBaseScales[aiNodeIndex] = afScale
	endif

	if aiNodeIndex == 0
		Node0BaseScale = afScale
	elseif aiNodeIndex == 1
		Node1BaseScale = afScale
	elseif aiNodeIndex == 2
		Node2BaseScale = afScale
	endif
EndFunction

Float Function GetNodeBaseScale(Int aiNodeIndex)
	if UseArrayFormat
		if aiNodeIndex >= 0 && aiNodeIndex < DynamicNodeBaseScales.Length
			Float scale = DynamicNodeBaseScales[aiNodeIndex]
			if scale > 0.0
				return scale
			endif
		endif
	endif

	if aiNodeIndex == 0
		return Node0BaseScale
	elseif aiNodeIndex == 1
		return Node1BaseScale
	elseif aiNodeIndex == 2
		return Node2BaseScale
	endif
	return 1.0
EndFunction
; Navigation
Function StartNavigation()
	Debug.Trace("[CSFVR] StartNavigation: setting up input")

	Int nodeTotal = GetTreeNodeCount()
	Int i = 0
	while i < nodeTotal
		Float nodeScale = 1.0
		ObjectReference marker = GetNodePositionRef(i)
		if marker
			nodeScale = marker.GetScale()
			if nodeScale <= 0.0
				nodeScale = 1.0
			endif
		endif
		SetNodeBaseScale(i, nodeScale)
		i += 1
	endwhile

	if ExitPositionRef
		ExitBaseScale = ExitPositionRef.GetScale()
		if ExitBaseScale <= 0.0
			ExitBaseScale = 1.0
		endif
	endif

	RegisterForControl("Activate")
	RegisterForModEvent("CSFVR_ThumbUp", "OnCSFVRThumbUp")
	RegisterForModEvent("CSFVR_ThumbDown", "OnCSFVRThumbDown")
	RegisterForModEvent("CSFVR_ThumbLeft", "OnCSFVRThumbLeft")
	RegisterForModEvent("CSFVR_ThumbRight", "OnCSFVRThumbRight")
	InputRegistered = true

	FocusedNodeSlot = -1
	LastNavTime = 0.0
	if nodeTotal > 0
		SetFocus(0)
	else
		SetFocus(nodeTotal)
	endif
EndFunction

Function StopNavigation()
	if InputRegistered
		UnregisterForAllControls()
		UnregisterForAllModEvents()
		InputRegistered = false
	endif
	if FocusedNodeSlot >= 0
		ClearFocusVisual(FocusedNodeSlot)
	endif
	FocusedNodeSlot = -1
EndFunction

Event OnControlDown(string control)
	if IsTearingDown || !IsReady
		return
	endif
	if control == "Activate"
		ActivateFocusedNode()
	endif
EndEvent

Event OnCSFVRThumbUp(String asEventName, String asStrArg, Float afNumArg, Form akSender)
	if IsTearingDown || !IsReady
		return
	endif

	Int neighborSlot = ResolveNeighborSlot(FocusedNodeSlot, 0)
	if UseArrayFormat && UseNeighborNavigation
		if neighborSlot >= 0
			SetFocus(neighborSlot)
		endif
		return
	endif

	if neighborSlot >= 0
		SetFocus(neighborSlot)
		return
	endif

	Int totalSlots = GetTotalSlots()
	Int nextSlot = (FocusedNodeSlot + 1) % totalSlots
	SetFocus(nextSlot)
EndEvent

Event OnCSFVRThumbDown(String asEventName, String asStrArg, Float afNumArg, Form akSender)
	if IsTearingDown || !IsReady
		return
	endif

	Int neighborSlot = ResolveNeighborSlot(FocusedNodeSlot, 1)
	if UseArrayFormat && UseNeighborNavigation
		if neighborSlot >= 0
			SetFocus(neighborSlot)
		endif
		return
	endif

	if neighborSlot >= 0
		SetFocus(neighborSlot)
		return
	endif

	Int totalSlots = GetTotalSlots()
	Int prevSlot = (FocusedNodeSlot - 1 + totalSlots) % totalSlots
	SetFocus(prevSlot)
EndEvent

Event OnCSFVRThumbLeft(String asEventName, String asStrArg, Float afNumArg, Form akSender)
	if IsTearingDown || !IsReady
		return
	endif

	Int neighborSlot = ResolveNeighborSlot(FocusedNodeSlot, 2)
	if neighborSlot >= 0
		SetFocus(neighborSlot)
	endif
EndEvent

Event OnCSFVRThumbRight(String asEventName, String asStrArg, Float afNumArg, Form akSender)
	if IsTearingDown || !IsReady
		return
	endif

	Int neighborSlot = ResolveNeighborSlot(FocusedNodeSlot, 3)
	if neighborSlot >= 0
		SetFocus(neighborSlot)
	endif
EndEvent

Function SetFocus(Int aiNewSlot)
	Int totalSlots = GetTotalSlots()
	if aiNewSlot < 0 || aiNewSlot >= totalSlots
		return
	endif
	if aiNewSlot == FocusedNodeSlot
		return
	endif

	if FocusedNodeSlot >= 0
		ClearFocusVisual(FocusedNodeSlot)
	endif

	FocusedNodeSlot = aiNewSlot
	ApplyFocusVisual(aiNewSlot)
	ShowFocusStatus(aiNewSlot)
	Debug.Trace("[CSFVR] Focus changed to slot " + aiNewSlot)
EndFunction

Function ApplyFocusVisual(Int aiSlot)
	ObjectReference nodeRef = GetSlotRef(aiSlot)
	if !nodeRef
		return
	endif

	Float baseScale = GetSlotBaseScale(aiSlot)
	nodeRef.SetScale(baseScale * FocusScaleMultiplier)
	if FocusShader
		FocusShader.Play(nodeRef, -1.0)
	endif
EndFunction

Function ClearFocusVisual(Int aiSlot)
	ObjectReference nodeRef = GetSlotRef(aiSlot)
	if !nodeRef
		return
	endif

	Float baseScale = GetSlotBaseScale(aiSlot)
	nodeRef.SetScale(baseScale)
	if FocusShader
		FocusShader.Stop(nodeRef)
	endif
EndFunction

Function ActivateFocusedNode()
	if FocusedNodeSlot < 0
		return
	endif

	SOS2VR_PerkNode node = GetSlotRef(FocusedNodeSlot) as SOS2VR_PerkNode
	if !node
		return
	endif

	Actor playerRef = Game.GetPlayer()
	if !playerRef
		return
	endif

	Debug.Trace("[CSFVR] ActivateFocusedNode: activating slot " + FocusedNodeSlot)
	node.ActivateFromController(playerRef)
EndFunction

ObjectReference Function GetSlotRef(Int aiSlot)
	Int nodeTotal = GetTreeNodeCount()
	if aiSlot >= 0 && aiSlot < nodeTotal
		return GetNodeRuntimeRef(aiSlot)
	endif
	if aiSlot == nodeTotal
		return ExitRef
	endif
	return None
EndFunction

Float Function GetSlotBaseScale(Int aiSlot)
	Int nodeTotal = GetTreeNodeCount()
	if aiSlot >= 0 && aiSlot < nodeTotal
		return GetNodeBaseScale(aiSlot)
	endif
	if aiSlot == nodeTotal
		return ExitBaseScale
	endif
	return 1.0
EndFunction

Int Function GetTotalSlots()
	Int nodeTotal = GetTreeNodeCount()
	if nodeTotal < 0
		nodeTotal = 0
	endif
	return nodeTotal + 1
EndFunction


