// Copyright Epic Games, Inc. All Rights Reserved.
// Use of this file is governed by the Unreal Engine End User License Agreement in LICENSE.txt (https://www.unrealengine.com/eula), unless a custom license from Epic governs your use.

using UnrealBuildTool;

public class XunProject : ModuleRules
{
	public XunProject(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

		PublicDependencyModuleNames.AddRange(new string[] {
			"Core",
			"CoreUObject",
			"Engine",
			"InputCore",
			"EnhancedInput",
			"AIModule",
			"StateTreeModule",
			"GameplayStateTreeModule",
			"UMG",
			"Slate"
		});

		PrivateDependencyModuleNames.AddRange(new string[] { });

		PublicIncludePaths.AddRange(new string[] {
			"XunProject",
			"XunProject/Variant_Platforming",
			"XunProject/Variant_Platforming/Animation",
			"XunProject/Variant_Combat",
			"XunProject/Variant_Combat/AI",
			"XunProject/Variant_Combat/Animation",
			"XunProject/Variant_Combat/Gameplay",
			"XunProject/Variant_Combat/Interfaces",
			"XunProject/Variant_Combat/UI",
			"XunProject/Variant_SideScrolling",
			"XunProject/Variant_SideScrolling/AI",
			"XunProject/Variant_SideScrolling/Gameplay",
			"XunProject/Variant_SideScrolling/Interfaces",
			"XunProject/Variant_SideScrolling/UI"
		});

		// Uncomment if you are using Slate UI
		// PrivateDependencyModuleNames.AddRange(new string[] { "Slate", "SlateCore" });

		// Uncomment if you are using online features
		// PrivateDependencyModuleNames.Add("OnlineSubsystem");

		// To include OnlineSubsystemSteam, add it to the plugins section in your uproject file with the Enabled attribute set to true
	}
}
