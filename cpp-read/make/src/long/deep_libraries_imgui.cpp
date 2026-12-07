#include "backends/imgui_impl_null.h"   // a stand-in for a real window and graphics card
#include "imgui.h"                      // Dear ImGui: every widget function
#include <cstdio>                       // std::printf: prints to the terminal

int main()
{
    IMGUI_CHECKVERSION();
    ImGui::CreateContext();   //#context
    ImGui_ImplNullPlatform_Init();   //#backend
    ImGui_ImplNullRender_Init();   //#backend

    float chargeLimitPercent {80.0f};   //#state
    bool chillMode {false};   //#state
    int resetPresses {0};   //#state

    for (int frame {0}; frame < 3; ++frame)   //#loop
    {
        ImGui_ImplNullPlatform_NewFrame();
        ImGui_ImplNullRender_NewFrame();
        ImGui::NewFrame();   //#newframe

        ImGui::Begin("Model S");   //#begin
        ImGui::Text("Charge limit: %.0f per cent", chargeLimitPercent);   //#text
        ImGui::SliderFloat("Limit", &chargeLimitPercent, 50.0f, 100.0f);   //#slider
        ImGui::Checkbox("Chill mode", &chillMode);   //#checkbox
        if (ImGui::Button("Reset"))   //#button
        {
            chargeLimitPercent = 80.0f;
            resetPresses = resetPresses + 1;
        }
        ImGui::End();   //#end

        ImGui::Render();   //#render
        std::printf("frame %d drawn, limit %.0f, reset pressed %d times\n", frame, chargeLimitPercent, resetPresses);
    }

    ImGui_ImplNullRender_Shutdown();
    ImGui_ImplNullPlatform_Shutdown();
    ImGui::DestroyContext();   //#destroy
    return 0;
}
