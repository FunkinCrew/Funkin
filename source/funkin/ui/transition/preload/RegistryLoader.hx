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

typedef RegistryReloader =
{
  /**
   * Throw away every entry and load them all again.
   */
  var loadAll:Void->Future<LoadEntriesResult>;

  /**
   * Reload only the entries whose data files changed. Returns the number of entries that were reloaded.
   */
  var ?reloadChanged:Array<String>->Int;
}

/**
 * A dedicated class for loading registries.
 */
class RegistryLoader
{
  /**
   * Loads all registries asynchronously.
   * @return A future containing an array of registry loading results.
   */
  public static function loadAll():Future<Array<Future<LoadEntriesResult>>>
  {
    var futures:Array<Future<LoadEntriesResult>> = [];

    for (registry in listRegistries())
    {
      futures.push(registry.loadAll());
    }

    return lime.app.Promises.allSettled(futures);
  }

  /**
   * Reloads changed files in all registries.
   * @param changedIds The asset IDs of the files that changed.
   * @return The number of entries that were reloaded.
   */
  public static function reloadChanged(changedIds:Array<String>):Int
  {
    var count:Int = 0;

    for (registry in listRegistries())
    {
      var reloadChanged:Null<Array<String>->Int> = registry.reloadChanged;
      if (reloadChanged == null) continue;

      count += reloadChanged(changedIds);
    }

    return count;
  }

  /**
   * List all the registries that can be reloaded.
   */
  static function listRegistries():Array<RegistryReloader>
  {
    return [
      {
        loadAll: SongRegistry.instance.loadEntriesAsync,
        reloadChanged: SongRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: LevelRegistry.instance.loadEntriesAsync,
        reloadChanged: LevelRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: NoteStyleRegistry.instance.loadEntriesAsync,
        reloadChanged: NoteStyleRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: PlayerRegistry.instance.loadEntriesAsync,
        reloadChanged: PlayerRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: PanelRegistry.instance.loadEntriesAsync,
        reloadChanged: PanelRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: ConversationRegistry.instance.loadEntriesAsync,
        reloadChanged: ConversationRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: DialogueBoxRegistry.instance.loadEntriesAsync,
        reloadChanged: DialogueBoxRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: SpeakerRegistry.instance.loadEntriesAsync,
        reloadChanged: SpeakerRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: AlbumRegistry.instance.loadEntriesAsync,
        reloadChanged: AlbumRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: StageRegistry.instance.loadEntriesAsync,
        reloadChanged: StageRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: StickerRegistry.instance.loadEntriesAsync,
        reloadChanged: StickerRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: FreeplayStyleRegistry.instance.loadEntriesAsync,
        reloadChanged: FreeplayStyleRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: SongEventRegistry.loadEventCacheAsync
      },
      {
        loadAll: NoteKindManager.loadNoteKindsAsync
      },
      {
        loadAll: CharacterRegistry.instance.loadEntriesAsync,
        reloadChanged: CharacterRegistry.instance.reloadEntriesForAssets
      },
      {
        loadAll: ModuleHandler.loadModuleCacheAsync
      },
    ];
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
