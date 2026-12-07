#include "backends/imgui_impl_null.h"   // a stand-in for a real window and graphics card
#include "imgui.h"                      // Dear ImGui: every widget function
#include <cstdio>                       // std::printf: prints to the terminal

int main()
{
    IMGUI_CHECKVERSION();
    ImGui::CreateContext();
    ImGui_ImplNullPlatform_Init();
    ImGui_ImplNullRender_Init();

    float chargeLimitPercent {80.0f};
    bool chillMode {false};
    int resetPresses {0};

    for (int frame {0}; frame < 3; ++frame)
    {
        ImGui_ImplNullPlatform_NewFrame();
        ImGui_ImplNullRender_NewFrame();
        ImGui::NewFrame();

        ImGui::Begin("Model S");
        ImGui::Text("Charge limit: %.0f per cent", chargeLimitPercent);
        ImGui::SliderFloat("Limit", &chargeLimitPercent, 50.0f, 100.0f);
        ImGui::Checkbox("Chill mode", &chillMode);
        if (ImGui::Button("Reset"))
        {
            chargeLimitPercent = 80.0f;
            resetPresses = resetPresses + 1;
        }
        ImGui::End();

        ImGui::Render();
        std::printf("frame %d drawn, limit %.0f, reset pressed %d times\n", frame, chargeLimitPercent, resetPresses);
    }

    ImGui_ImplNullRender_Shutdown();
    ImGui_ImplNullPlatform_Shutdown();
    ImGui::DestroyContext();
    return 0;
}
