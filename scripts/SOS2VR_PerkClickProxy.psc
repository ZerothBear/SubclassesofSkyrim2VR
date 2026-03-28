Scriptname SOS2VR_PerkClickProxy extends ObjectReference

SOS2VR_PerkNodeController Property Controller Auto Hidden
Int Property TargetNodeIndex = -1 Auto Hidden
Bool Property IsExitProxy = false Auto Hidden
Bool Property IsInitialized = false Auto Hidden

Function AssignProxy(SOS2VR_PerkNodeController akController, Int aiNodeIndex, Bool abIsExitProxy)
	Controller = akController
	TargetNodeIndex = aiNodeIndex
	IsExitProxy = abIsExitProxy
	IsInitialized = true
	self.BlockActivation(false)
	Debug.Trace("[CSFVR] PerkClickProxy.AssignProxy: ref=" + self + " nodeIndex=" + TargetNodeIndex + " exit=" + IsExitProxy)
EndFunction

Event OnLoad()
	self.BlockActivation(false)
	Debug.Trace("[CSFVR] PerkClickProxy.OnLoad: ref=" + self + " nodeIndex=" + TargetNodeIndex + " exit=" + IsExitProxy + " initialized=" + IsInitialized)
EndEvent

Event OnActivate(ObjectReference akActionRef)
	if akActionRef != Game.GetPlayer()
		return
	endif

	if !Controller || !IsInitialized
		Debug.Trace("[CSFVR] PerkClickProxy.OnActivate: uninitialized proxy " + self)
		return
	endif

	Debug.Trace("[CSFVR] PerkClickProxy.OnActivate: forwarding ref=" + self + " nodeIndex=" + TargetNodeIndex + " exit=" + IsExitProxy)
	Controller.OnProxyActivated(TargetNodeIndex, IsExitProxy, akActionRef)
EndEvent
