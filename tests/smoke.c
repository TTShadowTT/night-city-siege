/* smoke.c - The game plays itself headless (no window, no sound) and has to keep working.
 *
 * A stand-in platform layer: every plat_* call does nothing, except that saves are kept in memory. The autopilot
 * (game_set_bot) plays and restarts after every game over, and a frame is drawn every half second of game time.
 * Afterwards the last save is loaded into a fresh start, which has to give back the same coins.
 *
 *   make test              10 minutes of game time (on Linux under AddressSanitizer + UBSan, so a memory or
 *                          undefined-behaviour bug stops it with a report)
 *   build/test/smoke 60    an hour of game time */
#include "game.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static char saved[8192];

void plat_sound(int id, float vol) { (void)id; (void)vol; }
void plat_music(float vol) { (void)vol; }
int plat_day(void) { return 20000; }
int plat_daysec(void) { return 12 * 3600; }
int plat_load_data(char *buf, int cap)
{
    int n = (int)strlen(saved);
    if (n >= cap) n = cap - 1;
    memcpy(buf, saved, n);
    buf[n] = 0;
    return n;
}
void plat_save_data(const char *text) { snprintf(saved, sizeof saved, "%s", text); }
int plat_song_add(void) { return 0; }
void plat_song_remove(int i) { (void)i; }
void plat_song_map(int i, int map) { (void)i; (void)map; }
void plat_open_url(const char *url) { (void)url; }

int main(int argc, char **argv)
{
    int minutes = argc > 1 ? atoi(argv[1]) : 10, savedCoins = -1;
    void *work = calloc(1, game_workspace_size());
    if (!work) { fprintf(stderr, "FAIL: no memory for the workspace\n"); return 1; }

    game_init(12345, work);
    game_set_bot(1, 0);
    for (int t = 0; t < minutes * 60 * 60; t++) {
        game_tick();
        if (t % 30 == 0) game_render();
    }
    int kills = game_stat(STAT_KILLS), deaths = game_stat(STAT_DEATHS), bosses = game_stat(STAT_BOSSES);
    printf("%d min of autopilot: %d kills, %d bosses, %d game overs\n", minutes, kills, bosses, deaths);
    if (kills < minutes * 10) { fprintf(stderr, "FAIL: only %d kills - the game is stuck or the autopilot can't play\n", kills); return 1; }

    /* the same again, invincible, so one run gets deep: later districts, big bosses, the newer enemies */
    game_set_bot(1, 1);
    for (int t = 0; t < minutes * 60 * 60; t++) {
        game_tick();
        if (t % 30 == 0) game_render();
    }
    printf("%d min invincible: reached district %d wave %d, %d more bosses\n", minutes, game_stat(STAT_AREA) + 1, game_stat(STAT_WAVE),
           game_stat(STAT_BOSSES) - bosses);
    if (game_stat(STAT_KILLS) - kills < minutes * 10) { fprintf(stderr, "FAIL: the invincible run got stuck\n"); return 1; }
    int coins = game_stat(STAT_COINS);

    /* the autopilot never saves, so: autopilot off, M twice (music off and on again saves each time). The save starts
       "SLOP<version> <coins> ...", and a fresh start from it has to have those coins */
    game_set_bot(0, 0);
    for (int i = 0; i < 2; i++) { game_key(K_MUSIC, 1); game_key(K_MUSIC, 0); }
    if (sscanf(saved, "SLOP%*d %d", &savedCoins) != 1 || savedCoins != coins) {
        fprintf(stderr, "FAIL: the save should start with SLOP and %d coins: \"%.40s\"\n", coins, saved);
        return 1;
    }
    game_init(54321, work);
    if (game_stat(STAT_COINS) != savedCoins) {
        fprintf(stderr, "FAIL: saved %d coins, loaded %d\n", savedCoins, game_stat(STAT_COINS));
        return 1;
    }
    printf("save loads back: %d coins\nOK\n", savedCoins);
    free(work);
    return 0;
}
