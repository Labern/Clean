#include <SDL3/SDL.h>   // SDL: windows, input, drawing
#include <memory>       // std::unique_ptr: one owner, here with SDL's own function as the deleter

int main(int, char**)
{
    if (SDL_Init(SDL_INIT_VIDEO) == false)   //#init
    {
        SDL_Log("SDL could not start: %s", SDL_GetError());   //#error
        return 1;
    }

    {
        std::unique_ptr<SDL_Window, void (*)(SDL_Window*)> window {SDL_CreateWindow("Lap timer", 800, 450, SDL_WINDOW_RESIZABLE), SDL_DestroyWindow};   //#window
        std::unique_ptr<SDL_Renderer, void (*)(SDL_Renderer*)> renderer {SDL_CreateRenderer(window.get(), nullptr), SDL_DestroyRenderer};   //#renderer

        bool running {true};
        while (running)   //#loop
        {
            SDL_Event event;   //#event
            while (SDL_PollEvent(&event))   //#poll
            {
                if (event.type == SDL_EVENT_QUIT)   //#quit
                {
                    running = false;
                }
                if (event.type == SDL_EVENT_KEY_DOWN && event.key.key == SDLK_ESCAPE)   //#key
                {
                    running = false;
                }
            }

            SDL_SetRenderDrawColor(renderer.get(), 0, 0, 0, 255);   //#clear
            SDL_RenderClear(renderer.get());   //#clear

            SDL_FRect lapBar {100.0f, 200.0f, 600.0f, 50.0f};   //#rect
            SDL_SetRenderDrawColor(renderer.get(), 255, 255, 255, 255);   //#rect
            SDL_RenderFillRect(renderer.get(), &lapBar);   //#rect

            SDL_RenderPresent(renderer.get());   //#present
        }
    }   //#cleanup

    SDL_Quit();   //#quitsdl
    return 0;
}
