Scriptname CSFVR_OpenTreeEffect extends ActiveMagicEffect

String Property SkillId = "Destiny" Auto

Event OnEffectStart(Actor akTarget, Actor akCaster)
	if akCaster == Game.GetPlayer()
		CustomSkills.OpenCustomSkillMenu(SkillId)
	endif
EndEvent
