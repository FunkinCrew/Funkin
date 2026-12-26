package funkin.ui.transition.progress;

import funkin.assets.FunkinAssetCache;
import funkin.assets.Paths;
import funkin.data.loading.LoadingCharacterData;
import funkin.graphics.FunkinSprite;
import funkin.util.assets.FlxAnimationUtil;

/**
 * The character sprite that appears in the loading screen.
 *
 * TODO: Consolidate this with `ModMenuCharacter`, and `CharSelectCharacter`!
 * They all share similar functionality which can be reduced.
 * - Abnormal
 */
// @:nullSafety
class FunkinLoadingCharacter extends FunkinSprite
{
  /**
   * The default animation this character plays.
   */
  public static final DEFAULT_ANIMATION:String = 'idle';

  /**
   * The default animation prefix this character uses.
   */
  public static final DEFAULT_ANIMATION_PREFIX:String = 'run';

  /**
   * If the render type is an Adobe Animate Texture Atlas and no atlas settings are provided, use these.
   */
  public static final DEFAULT_ATLAS_SETTINGS = {
    swfMode: true,
    cacheOnLoad: false,
    filterQuality: 1,
    applyStageMatrix: false,
    useRenderTexture: false,
    postStageMatrixApply: false
  };

  var data:Null<LoadingCharacterData> = null;
  var isPixel:Bool = false;
  var offsets:Array<Float> = [0, 0];

  public function new()
  {
    super();
  }

  /**
   * Loads the specified character from a parsed data structure.
   * @param newData The new character data to load.
   * @param graphicPath The path to the character's graphic.
   * @param modId The ID of the mod that this character belongs to.
   */
  public function loadCharacter(newData:LoadingCharacterData, graphicPath:String, modId:String):Void
  {
    data = newData;

    visible = false;
    var onAtlasLoaded = () ->
    {
      if (this.graphic == null)
      {
        switch (data.renderType)
        {
          case 'animateatlas':
            var animateAtlasBuilder:AnimateAtlasAssetPathBuilder = Paths.animateAtlas(graphicPath);
            for (path in animateAtlasBuilder.image())
            {
              FunkinAssetCache.instance.permaCacheFlxGraphic(path.id, this.graphic);
            }
          default:
            FunkinAssetCache.instance.permaCacheFlxGraphic(graphicPath, this.graphic);
        }
      }
      scale.set(data.scale, data.scale);
      updateHitbox();
      visible = true;

      this.setPosition(FlxG.width - (this.width + data.offsets[0]), FlxG.height - (this.height + data.offsets[1]));

      // Apply animation depending on the render type.
      switch (data.renderType)
      {
        case 'animateatlas':
          FlxAnimationUtil.addTextureAtlasAnimation(this, {
            name: DEFAULT_ANIMATION,
            prefix: DEFAULT_ANIMATION_PREFIX,
            looped: true,
          });
        default:
          FlxAnimationUtil.addAtlasAnimation(this, {
            name: DEFAULT_ANIMATION,
            prefix: DEFAULT_ANIMATION_PREFIX,
            looped: true,
          });
      }
      this.animation.play(DEFAULT_ANIMATION);
    }

    #if html5
    switch (data.renderType)
    {
      case 'animateatlas':
        loadTextureAtlasAsync(graphicPath, getAtlasSettings(), modId).onComplete((_sprite:FunkinSprite) -> onAtlasLoaded()).onError((error:Dynamic) ->
        {
          trace(' FUNKIN LOADING CHARACTER '.bold().bg_orange() + ' Failed to load $graphicPath from mod $modId: $error');
          loadSparrow('ui/loading/characters/bf/bf', '');
          onAtlasLoaded();
        });
      case 'packer':
        loadPackerAsync(graphicPath, modId).onComplete((_sprite:FunkinSprite) -> onAtlasLoaded()).onError((error:Dynamic) ->
        {
          trace(' FUNKIN LOADING CHARACTER '.bold().bg_orange() + ' Failed to load $graphicPath from mod $modId: $error');
          loadSparrow('ui/loading/characters/bf/bf', '');
          onAtlasLoaded();
        });
      default:
        loadSparrowAsync(graphicPath, modId).onComplete((_sprite:FunkinSprite) -> onAtlasLoaded()).onError((error:Dynamic) ->
        {
          trace(' FUNKIN LOADING CHARACTER '.bold().bg_orange() + ' Failed to load $graphicPath from mod $modId: $error');
          loadSparrow('ui/loading/characters/bf/bf', '');
          onAtlasLoaded();
        });
    }
    #else
    try
    {
      switch (data.renderType)
      {
        case 'animateatlas':
          loadTextureAtlas(graphicPath, null, getAtlasSettings(), modId);
        case 'packer':
          loadPacker(graphicPath, modId);
        default:
          loadSparrow(graphicPath, modId);
      }
    }
    catch (error:Dynamic)
    {
      trace(' FUNKIN LOADING CHARACTER '.bold().bg_orange() + ' Failed to load $graphicPath from mod $modId: ${Std.string(error)}');
      loadSparrow('ui/loading/characters/bf/bf', '');
    }
    onAtlasLoaded();
    #end
    if (data.isPixel)
    {
      this.isPixel = true;
      this.antialiasing = false;
    }
  }

  /**
   * Get the configuration for the texture atlas.
   * @return The configuration for the texture atlas.
   */
  public function getAtlasSettings():AtlasSpriteSettings
  {
    return cast data.atlasSettings ?? DEFAULT_ATLAS_SETTINGS;
  }
}
