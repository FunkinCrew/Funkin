package funkin.ui.options;

import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.FlxG;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.math.FlxPoint;
import funkin.ui.AtlasText.AtlasFont;
import funkin.ui.Page;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import funkin.ui.TextMenuList.TextMenuItem;
import funkin.ui.options.items.CheckboxPreferenceItem;
import funkin.ui.options.items.NumberPreferenceItem;
import funkin.ui.options.items.EnumPreferenceItem;
import funkin.ui.debug.FunkinDebugDisplay.DebugDisplayMode;
#if FEATURE_TOUCH_CONTROLS
import funkin.touch.ui.FunkinBackButton;
import funkin.touch.input.ControlsHandler;
import funkin.touch.ui.FunkinHitbox.FunkinHitboxControlSchemes;
import funkin.util.TouchUtil;
import funkin.util.SwipeUtil;
#end
import funkin.util.HapticUtil;
import lime.ui.WindowVSyncMode;
import funkin.util.WindowUtil;
import funkin.util.WindowUtil.NVIDIAReflex;

class PreferencesMenu extends Page<OptionsState.OptionsMenuPageName>
{
  var items:TextMenuList;
  var preferenceItems:FlxTypedSpriteGroup<FlxSprite>;
  var preferenceDesc:Array<String> = [];
  var itemDesc:FlxText;
  var itemDescBox:FunkinSprite;
  var menuCamera:FlxCamera;
  var hudCamera:FlxCamera;
  var camFollow:FlxObject;

  public function new()
  {
    super();

    menuCamera = new FunkinCamera('prefMenu');
    FlxG.cameras.add(menuCamera, false);
    menuCamera.bgColor = 0x0;

    hudCamera = new FlxCamera();
    FlxG.cameras.add(hudCamera, false);
    hudCamera.bgColor = 0x0;

    camera = menuCamera;

    add(items = new TextMenuList());
    add(preferenceItems = new FlxTypedSpriteGroup<FlxSprite>());

    add(itemDescBox = new FunkinSprite());
    itemDescBox.cameras = [hudCamera];

    add(itemDesc = new FlxText(0, 0, 1180, null, 32));
    itemDesc.cameras = [hudCamera];

    createPrefItems();
    createPrefDescription();

    camFollow = new FlxObject(FlxG.width / 2, 0, 140, 70);

    menuCamera.follow(camFollow, null, 0.085);
    var margin = 160;
    menuCamera.deadzone.set(0, margin, menuCamera.width, menuCamera.height - margin * 2);
    menuCamera.minScrollY = 0;

    items.onChange.add(function(selected)
    {
      updatePrefDescription(preferenceDesc[items.selectedIndex]);
    });

    #if FEATURE_TOUCH_CONTROLS
    var backButton:FunkinBackButton = new FunkinBackButton(FlxG.width - 230, FlxG.height - 200, exit, 1.0);
    add(backButton);
    #end
  }

  /**
   * Create the description for preferences.
   */
  function createPrefDescription():Void
  {
    itemDescBox.makeSolidColor(1, 1, FlxColor.BLACK);
    itemDescBox.alpha = 0.6;
    itemDesc.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 32, FlxColor.WHITE, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    itemDesc.borderSize = 3;

    // Update the text and description box.
    updatePrefDescription(preferenceDesc[items.selectedIndex]);
  }

  /**
   * Update the description for preferences.
   * @param description The new description to display.
   */
  function updatePrefDescription(description:String):Void
  {
    itemDesc.text = description;
    itemDesc.updateHitbox();
    itemDesc.screenCenter();
    itemDesc.y += 270;

    var textWidth = Math.max(itemDesc.fieldWidth, itemDesc.textField.textWidth);
    var boxWidth = Std.int(Math.ceil(textWidth + 20));
    var boxHeight = Std.int(Math.ceil(itemDesc.height + 25));

    itemDescBox.setGraphicSize(boxWidth, boxHeight);
    itemDescBox.updateHitbox();
    itemDescBox.setPosition(itemDesc.x + (itemDesc.width - itemDescBox.width) / 2, itemDesc.y - 10);
  }

  /**
   * Create the menu items for each of the preferences.
   */
  function createPrefItems():Void
  {
    #if FEATURE_NAUGHTYNESS
    createPrefItemCheckbox('Naughtyness', 'When enabled, raunchy content (such as swearing, etc.) is displayed.', function(value:Bool):Void
    {
      Preferences.naughtyness = value;
    }, Preferences.naughtyness);
    #end
    createPrefItemCheckbox('Downscroll', 'When enabled, notes move downwards toward the strumline at the bottom of the screen.', function(value:Bool):Void
    {
      Preferences.downscroll = value;
    }, Preferences.downscroll,
      #if FEATURE_TOUCH_CONTROLS ControlsHandler.hasExternalInputDevice
      || Preferences.controlsScheme != FunkinHitboxControlSchemes.Arrows
      #end);
    createPrefItemPercentage('Strumline Background', 'Show a semi-transparent background behind the strumline.', function(value:Int):Void
    {
      Preferences.strumlineBackgroundOpacity = value;
    }, Preferences.strumlineBackgroundOpacity);
    #if FEATURE_HAPTICS
    createPrefItemEnum('Haptics', 'When enabled, the game plays haptic feedback effects.', [
      "All" => HapticsMode.ALL,
      "Notes Only" => HapticsMode.NOTES_ONLY,
      "None" => HapticsMode.NONE,
    ], function(key:String, value:HapticsMode):Void
    {
      Preferences.hapticsMode = value;
    }, switch (Preferences.hapticsMode)
      {
        case HapticsMode.NOTES_ONLY:
          "Notes Only";
        case HapticsMode.NONE:
          "None";
        default:
          "All";
      });
    createPrefItemNumber('Haptics Intensity', 'Intensity multiplier for all haptic feedback effects.', function(value:Float)
    {
      Preferences.hapticsIntensityMultiplier = value;
    }, null, Preferences.hapticsIntensityMultiplier, 0.1, 5, 0.1, 1);
    #end
    #if mobile
    createPrefItemEnum('Resolution', 'Lower resolutions save performance and battery, Native gives the best visuals.', [
      "Performance" => Preferences.RENDER_SCALE_PERFORMANCE,
      "Balanced" => Preferences.RENDER_SCALE_BALANCED,
      "Quality" => Preferences.RENDER_SCALE_QUALITY,
      "Native" => Preferences.RENDER_SCALE_NATIVE,
    ], function(key:String, value:Int):Void
    {
      Preferences.renderScale = value;
    }, switch (Preferences.renderScale)
      {
        case Preferences.RENDER_SCALE_PERFORMANCE:
          "Performance";
        case Preferences.RENDER_SCALE_BALANCED:
          "Balanced";
        case Preferences.RENDER_SCALE_QUALITY:
          "Quality";
        default:
          "Native";
      });
    #end
    createPrefItemCheckbox(
      'Flashing Lights',
      'When disabled, flashing effects are dampened. Useful for people with photosensitive epilepsy.',
      function(value:Bool):Void
      {
        Preferences.flashingLights = value;
      },
      Preferences.flashingLights
    );
    createPrefItemEnum('Colorblind Mode', 'Protan is red, Deutan is green, Tritan is blue.', [
      "Off" => "Off",
      "Protanopia" => "Protanopia",
      "Deuteranopia" => "Deuteranopia",
      "Tritanopia" => "Tritanopia",
    ], function(key:String, value:String):Void
    {
      Preferences.colorblindMode = value;
    }, Preferences.colorblindMode);
    createPrefItemEnum('Colorblind Filter', 'Correct helps tell colors apart. Simulate previews how colorblindness looks.', [
      "Correct" => false,
      "Simulate" => true,
    ], function(key:String, value:Bool):Void
    {
      Preferences.colorblindSimulate = value;
    }, Preferences.colorblindSimulate ? "Simulate" : "Correct");
    createPrefItemPercentage('Colorblind Strength', 'How strongly the colorblind filter is applied.', function(value:Int):Void
    {
      Preferences.colorblindStrength = value;
    }, Preferences.colorblindStrength);
    createPrefItemCheckbox('Camera Zooms', 'When enabled, the camera bounces during songs.', function(value:Bool):Void
    {
      Preferences.zoomCamera = value;
    }, Preferences.zoomCamera);
    createPrefItemCheckbox('Subtitles', 'When enabled, subtitles appear during some songs and cutscenes.', function(value:Bool):Void
    {
      Preferences.subtitles = value;
    }, Preferences.subtitles);
    #if FEATURE_DEBUG_DISPLAY
    // note: technically we can do DebugDisplayMode.Advanced => DebugDisplayMode.Advanced, etc. here, but that's a bit headache inducing.
    createPrefItemEnum('Debug Display', 'When enabled, FPS and other debug stats are displayed.', [
      "Advanced" => DebugDisplayMode.Advanced,
      "Simple" => DebugDisplayMode.Simple,
      "Off" => DebugDisplayMode.Off
    ], (key:String, value:DebugDisplayMode) ->
      {
        Preferences.debugDisplay = value;
      }, Preferences.debugDisplay);
    createPrefItemPercentage('Debug Display BG', "Adjust the debug display's background opacity.", function(value:Int):Void
    {
      Preferences.debugDisplayBGOpacity = value;
    }, Preferences.debugDisplayBGOpacity);
    #end
    #if !mobile
    createPrefItemCheckbox('Pause on Unfocus', 'When enabled, the game automatically pauses when losing focus.', function(value:Bool):Void
    {
      Preferences.autoPause = value;
    }, Preferences.autoPause);
    createPrefItemCheckbox('Launch in Fullscreen', 'When enabled, the game automatically starts up in fullscreen mode.', function(value:Bool):Void
    {
      Preferences.autoFullscreen = value;
    }, Preferences.autoFullscreen);
    #end

    #if lime_bgfx
    if (Preferences.getAvailableRenderers().length > 2)
    {
      createPrefItemEnum(
        'Renderer',
        'Which render backend the game should run on. Requires a restart.\nCurrently running ${Preferences.getRendererName(lime.graphics.bgfx.BGFX.getRendererType())}',
        [for (name in Preferences.getAvailableRendererNames()) name => name],
        function(key:String, value:String):Void
        {
          Preferences.renderer = value;
        },
        Preferences.renderer
      );
    }
    #end

    // disable on mobile and web since it barely has any effect
    #if !(mobile || web)
    createPrefItemEnum('VSync', "When enabled, the game attempts to match the framerate with your monitor's refresh rate.", [
      "Off" => WindowVSyncMode.OFF,
      "On" => WindowVSyncMode.ON,
      #if !lime_bgfx
      "Adaptive" => WindowVSyncMode.ADAPTIVE,
      #end
    ], function(key:String, value:WindowVSyncMode):Void
    {
      trace("Setting vsync mode to " + key);
      Preferences.vsyncMode = value;
    }, switch (Preferences.vsyncMode)
      {
        case WindowVSyncMode.OFF:
          "Off";
        case WindowVSyncMode.ON:
          "On";
        case WindowVSyncMode.ADAPTIVE:
          "Adaptive";
      });
    #if lime_bgfx
    if (WindowUtil.supportsReflex())
    {
      createPrefItemEnum(
        'Low Latency',
        'Toggles NVIDIA Reflex Low Latency to sync the CPU and GPU in order of reducing input latency.\nBoost also keeps GPU clocks high under light loads.',
        [
          "Disabled" => NVIDIAReflex.OFF,
          "Enabled" => NVIDIAReflex.ON,
          "Boost" => NVIDIAReflex.BOOST,
        ],
        function(key:String, value:NVIDIAReflex):Void
        {
          Preferences.nvReflex = value;
        },
        switch (Preferences.nvReflex)
        {
          case NVIDIAReflex.ON:
            "Enabled";
          case NVIDIAReflex.BOOST:
            "Boost";
          default:
            "Disabled";
        }
      );
    }
    #end
    createPrefItemCheckbox(
      'Unlocked Framerate',
      'When enabled, the framerate is unlocked.\nIgnores the FPS cap. Warning: May cause instability!',
      function(value:Bool):Void
      {
        Preferences.unlockedFramerate = value;
      },
      Preferences.unlockedFramerate
    );
    createPrefItemNumber(
      'FPS',
      'The maximum framerate that the game targets.\nThis setting is mutually exclusive with Unlocked Framerate.',
      function(value:Float)
      {
        Preferences.framerate = Std.int(value);
      },
      null,
      Preferences.framerate,
      30,
      500,
      5,
      0
    );
    #end

    #if FEATURE_SCREENSHOTS
    createPrefItemCheckbox('Hide Mouse', 'When enabled, the mouse is hidden while taking a screenshot.', function(value:Bool):Void
    {
      Preferences.shouldHideMouse = value;
    }, Preferences.shouldHideMouse);
    createPrefItemCheckbox('Fancy Preview', 'When enabled, a preview is shown after taking a screenshot.', function(value:Bool):Void
    {
      Preferences.fancyPreview = value;
    }, Preferences.fancyPreview);
    createPrefItemCheckbox('Preview on Save', 'When enabled, the preview is only shown after a screenshot is saved.', function(value:Bool):Void
    {
      Preferences.previewOnSave = value;
    }, Preferences.previewOnSave);
    #end

    #if FEATURE_DISCORD_RPC
    createPrefItemCheckbox('Discord RPC', 'Toggles Discord RPC.', function(value:Bool):Void
    {
      Preferences.enabledDiscordRPC = value;
    }, Preferences.enabledDiscordRPC);
    #end
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);

    // Positions the camera to the selected item.
    if (items != null) camFollow.y = items.selectedItem.y;

    // Indent the selected item.
    items.forEach(function(daItem:TextMenuItem)
    {
      var thyOffset:Int = 0;
      // Initializing thy text width (if thou text present)
      var thyTextWidth:Int = 0;
      switch (Type.typeof(daItem))
      {
        case TClass(CheckboxPreferenceItem):
          thyTextWidth = 0;
          thyOffset = 0;
        case TClass(EnumPreferenceItem):
          thyTextWidth = cast(daItem, EnumPreferenceItem<Dynamic>).lefthandText.getWidth();
          thyOffset = 0 + thyTextWidth - 75;
        case TClass(NumberPreferenceItem):
          thyTextWidth = cast(daItem, NumberPreferenceItem).lefthandText.getWidth();
          thyOffset = 0 + thyTextWidth - 75;
        default:
          // Huh?
      }

      if (items.selectedItem == daItem)
      {
        thyOffset += 150;
      }
      else
      {
        thyOffset += 120;
      }

      daItem.x = thyOffset + funkin.ui.FullScreenScaleMode.gameNotchSize.x;
    });
  }

  // - Preference item creation methods -
  // Should be moved into a separate PreferenceItems class but you can't access PreferencesMenu.items and PreferencesMenu.preferenceItems from outside.

  /**
   * Creates a pref item that works with booleans
   * @param onChange Gets called every time the player changes the value; use this to apply the value
   * @param defaultValue The value that is loaded in when the pref item is created (usually your Preferences.settingVariable)
   */
  function createPrefItemCheckbox(prefName:String, prefDesc:String, onChange:Bool->Void, defaultValue:Bool, available:Bool = true):Void
  {
    var checkbox:CheckboxPreferenceItem = new CheckboxPreferenceItem(
      funkin.ui.FullScreenScaleMode.gameNotchSize.x,
      120 * (items.length - 1 + 1),
      defaultValue,
      available
    );

    items.createItem(0, (120 * items.length) + 30, prefName, AtlasFont.BOLD, function()
    {
      var value = !checkbox.currentValue;
      onChange(value);
      checkbox.currentValue = value;
    }, false, available);

    preferenceItems.add(checkbox);
    preferenceDesc.push(prefDesc);
  }

  /**
   * Creates a pref item that works with general numbers
   * @param onChange Gets called every time the player changes the value; use this to apply the value
   * @param valueFormatter Will get called every time the game needs to display the float value; use this to change how the displayed value looks
   * @param defaultValue The value that is loaded in when the pref item is created (usually your Preferences.settingVariable)
   * @param min Minimum value (example: 0)
   * @param max Maximum value (example: 10)
   * @param step The value to increment/decrement by (default = 0.1)
   * @param precision Rounds decimals up to a `precision` amount of digits (ex: 4 -> 0.1234, 2 -> 0.12)
   */
  function createPrefItemNumber(prefName:String,
    prefDesc:String,
    onChange:Float->Void,
    ?valueFormatter:Float->String,
    defaultValue:Float,
    min:Float,
    max:Float,
    step:Float = 0.1,
    precision:Int):Void
  {
    var item = new NumberPreferenceItem(
      funkin.ui.FullScreenScaleMode.gameNotchSize.x,
      (120 * items.length) + 30,
      prefName,
      defaultValue,
      min,
      max,
      step,
      precision,
      onChange,
      valueFormatter
    );
    items.addItem(prefName, item);
    preferenceItems.add(item.lefthandText);
    preferenceDesc.push(prefDesc);
  }

  /**
   * Creates a pref item that works with number percentages
   * @param onChange Gets called every time the player changes the value; use this to apply the value
   * @param defaultValue The value that is loaded in when the pref item is created (usually your Preferences.settingVariable)
   * @param min Minimum value (default = 0)
   * @param max Maximum value (default = 100)
   */
  function createPrefItemPercentage(prefName:String, prefDesc:String, onChange:Int->Void, defaultValue:Int, min:Int = 0, max:Int = 100):Void
  {
    var newCallback = function(value:Float)
    {
      onChange(Std.int(value));
    };
    var formatter = function(value:Float)
    {
      return '${value}%';
    };
    var item = new NumberPreferenceItem(
      funkin.ui.FullScreenScaleMode.gameNotchSize.x,
      (120 * items.length) + 30,
      prefName,
      defaultValue,
      min,
      max,
      10,
      0,
      newCallback,
      formatter
    );
    items.addItem(prefName, item);
    preferenceItems.add(item.lefthandText);
    preferenceDesc.push(prefDesc);
  }

  /**
   * Creates a pref item that works with enums
   * @param values Maps enum values to display strings _(ex: `NoteHitSoundType.PingPong => "Ping pong"`)_
   * @param onChange Gets called every time the player changes the value; use this to apply the value
   * @param defaultValue The value that is loaded in when the pref item is created (usually your Preferences.settingVariable)
   */
  function createPrefItemEnum<T>(prefName:String, prefDesc:String, values:Map<String, T>, onChange:String->T->Void, defaultKey:String):Void
  {
    var item = new EnumPreferenceItem<T>(funkin.ui.FullScreenScaleMode.gameNotchSize.x, (120 * items.length) + 30, prefName, values, defaultKey, onChange);
    items.addItem(prefName, item);
    preferenceItems.add(item.lefthandText);
    preferenceDesc.push(prefDesc);
  }

  override function exit():Void
  {
    camFollow.setPosition(640, 30);
    menuCamera.snapToTarget();
    super.exit();
  }
}
