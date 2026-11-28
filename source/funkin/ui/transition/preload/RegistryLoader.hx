package funkin.ui.transition.preload;

import lime.app.Future;
import funkin.data.BaseRegistry.LoadEntriesResult;
import funkin.data.quickpanel.PanelRegistry;
import funkin.data.character.CharacterRegistry;
import funkin.data.dialogue.ConversationRegistry;
import funkin.data.dialogue.DialogueBoxRegistry;
import funkin.data.dialogue.SpeakerRegistry;
import funkin.data.freeplay.album.AlbumRegistry;
import funkin.data.freeplay.player.PlayerRegistry;
import funkin.data.freeplay.style.FreeplayStyleRegistry;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.data.song.SongRegistry;
import funkin.data.stickers.StickerRegistry;
import funkin.data.event.SongEventRegistry;
import funkin.data.stage.StageRegistry;
import funkin.data.story.level.LevelRegistry;
import funkin.modding.module.ModuleHandler;
import funkin.play.notes.notekind.NoteKindManager;

/**
 * A dedicated class for loading registries.
 */
class RegistryLoader
{
  /**
   * Loads all registries asynchronously.
   * @return A future containing an array of registry loading results.
   */
  public static function loadAsync():Future<Array<Future<LoadEntriesResult>>>
  {
    var futures:Array<Future<LoadEntriesResult>> = queryRegistryFutures();
    return lime.app.Promises.allSettled(futures);
  }

  static function queryRegistryFutures():Array<Future<LoadEntriesResult>>
  {
    return [
      SongRegistry.instance.loadEntriesAsync(),
      LevelRegistry.instance.loadEntriesAsync(),
      NoteStyleRegistry.instance.loadEntriesAsync(),
      PlayerRegistry.instance.loadEntriesAsync(),
      PanelRegistry.instance.loadEntriesAsync(),
      ConversationRegistry.instance.loadEntriesAsync(),
      DialogueBoxRegistry.instance.loadEntriesAsync(),
      SpeakerRegistry.instance.loadEntriesAsync(),
      AlbumRegistry.instance.loadEntriesAsync(),
      StageRegistry.instance.loadEntriesAsync(),
      StickerRegistry.instance.loadEntriesAsync(),
      FreeplayStyleRegistry.instance.loadEntriesAsync(),
      SongEventRegistry.loadEventCacheAsync(),
      NoteKindManager.loadNoteKindsAsync(),
      CharacterRegistry.instance.loadEntriesAsync(),
      ModuleHandler.loadModuleCacheAsync()
    ];
  }
}
