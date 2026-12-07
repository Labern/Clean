using UnrealBuildTool;

public class MirrorGame : ModuleRules   //#module
{
    public MirrorGame(ReadOnlyTargetRules Target) : base(Target)
    {
        PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

        PublicDependencyModuleNames.AddRange(new string[] { "Core", "CoreUObject", "Engine", "InputCore", "EnhancedInput" });   //#depends
    }
}
