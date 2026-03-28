Scriptname SOS2VR_OpenTreeEffect extends ActiveMagicEffect

String Property SkillId = "Destiny" Auto

Event OnEffectStart(Actor akTarget, Actor akCaster)
	if akCaster == Game.GetPlayer()
		SOS2VR_CustomSkills.OpenCustomSkillMenu(SkillId)
	endif
EndEvent
