#include <SDL3/SDL.h>   // SDL: windows, input, drawing
#include <memory>       // std::unique_ptr: one owner, here with SDL's own function as the deleter

int main(int, char**)
{
    if (SDL_Init(SDL_INIT_VIDEO) == false)
    {
        SDL_Log("SDL could not start: %s", SDL_GetError());
        return 1;
    }

    {
        std::unique_ptr<SDL_Window, void (*)(SDL_Window*)> window {SDL_CreateWindow("Lap timer", 800, 450, SDL_WINDOW_RESIZABLE), SDL_DestroyWindow};
        std::unique_ptr<SDL_Renderer, void (*)(SDL_Renderer*)> renderer {SDL_CreateRenderer(window.get(), nullptr), SDL_DestroyRenderer};

        bool running {true};
        while (running)
        {
            SDL_Event event;
            while (SDL_PollEvent(&event))
            {
                if (event.type == SDL_EVENT_QUIT)
                {
                    running = false;
                }
                if (event.type == SDL_EVENT_KEY_DOWN && event.key.key == SDLK_ESCAPE)
                {
                    running = false;
                }
            }

            SDL_SetRenderDrawColor(renderer.get(), 0, 0, 0, 255);
            SDL_RenderClear(renderer.get());

            SDL_FRect lapBar {100.0f, 200.0f, 600.0f, 50.0f};
            SDL_SetRenderDrawColor(renderer.get(), 255, 255, 255, 255);
            SDL_RenderFillRect(renderer.get(), &lapBar);

            SDL_RenderPresent(renderer.get());
        }
    }

    SDL_Quit();
    return 0;
}
