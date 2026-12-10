package funkin.ui.modmenu;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.math.FlxMath;
import flixel.tweens.FlxEase;
import flixel.util.FlxColor;
import funkin.graphics.FunkinSprite;
import funkin.modding.PolymodHandler;
import funkin.util.FileUtil;
import funkin.util.WindowUtil;
import haxe.io.Path;
import polymod.PolymodConfig;
#if FEATURE_ONE_CLICK_INSTALL
import funkin.modding.install.ModInstaller.OneClickMod;
import funkin.modding.install.ModInstaller.OneClickRequest;
import funkin.modding.install.ModInstaller;
import funkin.modding.install.OneClickInstallHandler;
#end

/**
 * Manages mod menu installing!
 * Drag and drop + One-click install are handled here.
 * It will NOT however handle the input or the lists, thats a different job.
 */
class ModMenuInstaller
{
  /**
   * How long would it take to reveal the drop overlay, in seconds.
   */
  static inline final SHOW_DURATION:Float = 0.5;

  /**
   * How long would it take to hide the drop overlay, in seconds.
   */
  static inline final HIDE_DURATION:Float = -0.2;

  /**
   * The max alpha for the dark background.
   */
  static inline final DARKNESS_MAX_ALPHA:Float = 0.72;

  /**
   * The zIndex value for the dark background.
   */
  static inline final DARKNESS_Z_INDEX:Int = 3000;

  static inline final ESTIMATE_SAMPLE_TIME:Float = 1.0;
  static inline final ESTIMATE_SMOOTHING:Float = 0.3;

  /**
   * Called when the install finishes
   */
  final onInstalled:Void->Void;

  /**
   * Callback to disable/enable input.
   */
  final setInputEnabled:Bool->Void;

  /**
   * Whether the drop overlay is currently visible and hovering or not.
   */
  public var isHovering(default, null):Bool = false;

  /**
   * Gets the drop overlay zIndex, which is supposed to be at the very top
   */
  public var topZIndex(get, never):Int;

  /**
   * The dark bg behind the drop overlay.
   */
  var darkness:FunkinSprite;

  /**
   * The drop here to install overlay.
   */
  var dropTarget:FunkinSprite;

  /**
   * Current duration.
   */
  var duration:Float = SHOW_DURATION;

  /**
   * elapsed.
   */
  var elapsed:Float = 0;

  /**
   * Whether animation is done.
   * Defaults to finished so the first frames of the menu don't run the animation maths.
   */
  var animDone:Bool = true;

  #if FEATURE_ONE_CLICK_INSTALL
  /**
   * The pop up for one click install.
   */
  public var popup(default, null):ModMenuInstallPopup;

  /**
   * The pending installation we have.
   */
  var pendingInstall:Null<OneClickMod> = null;

  /**
   * Whether the installation was cancelled or not.
   */
  var installCancelled:Bool = false;

  /**
   * Whether this installer still has a menu to update
   */
  var uiAttached:Bool = true;

  /**
   * Whether metadata lookup, download, or installation is in progress
   */
  var installActive:Bool = false;

  var archiveInstallActive:Bool = false;
  var pendingArchives:Array<String> = [];
  var archiveInstallActive:Bool = false;
  var archiveInstallErrors:Array<String> = [];
  #end

  /**
   * Creates a new installer instance.
   * @param onInstalled What to call once installing finishes.
   * @param setInputEnabled What to call to toggle the input.
   */
  public function new(onInstalled:Void->Void, setInputEnabled:Bool->Void)
  {
    this.onInstalled = onInstalled;
    this.setInputEnabled = setInputEnabled;
  }

  /**
   * Builds the drop overlay and the one-click install pop-up.
   * @param camera The camera to use.
   */
  public function build(camera:FlxCamera):Void
  {
    if (ModMenuState.instance == null) return;
    buildDropOverlay(camera);

    #if FEATURE_ONE_CLICK_INSTALL
    uiAttached = true;
    popup = new ModMenuInstallPopup();
    popup.zIndex = topZIndex + 1;
    popup.setCamera(camera);
    ModMenuState.instance.add(popup);
    #if sys
    OneClickInstallHandler.attachInstallPopup(popup);
    #end
    #end
  }

  #if FEATURE_ONE_CLICK_INSTALL
  function showInstallBusy(title:String, detail:String):Void
  {
    #if sys
    OneClickInstallHandler.updateInstallProgress(title, detail, null);
    #else
    if (uiAttached) popup.showBusy(title, detail);
    #end
  }

  function showInstallProgress(title:String, detail:String, ratio:Float, estimate:String = ''):Void
  {
    #if sys
    OneClickInstallHandler.updateInstallProgress(title, detail, ratio, estimate);
    #else
    if (uiAttached) popup.showProgress(title, detail, ratio, estimate);
    #end
  }

  function showInstallResult(title:String, detail:String, icon:Null<openfl.utils.ByteArray> = null):Void
  {
    #if sys
    OneClickInstallHandler.reportInstallResult(title, detail, icon);
    #else
    if (uiAttached) popup.showResult(title, detail);
    #end
  }

  function setInstallIcon(bytes:openfl.utils.ByteArray):Void
  {
    #if sys
    OneClickInstallHandler.updateInstallIcon(bytes);
    #else
    if (uiAttached) popup.setIcon(bytes);
    #end
  }
  #end

  /**
   * Updates the installer, duh
   * @param delta Delta
   */
  public function update(delta:Float):Void
  {
    if (animDone) return;

    elapsed += delta;
    var t = elapsed / duration;

    var adjustT = t;
    if (adjustT < 0) adjustT += 1;

    if (t > 1)
    {
      t = 1;
      animDone = true;
    }
    else if (t < -1)
    {
      t = -1;
      animDone = true;
      dropTarget.visible = false;
      darkness.visible = false;
    }

    dropTarget.alpha = FlxMath.lerp(0, 1, FlxEase.backOut(adjustT));
    darkness.alpha = FlxMath.lerp(0, DARKNESS_MAX_ALPHA, FlxEase.backOut(adjustT));
  }

  // DRAG AND DROP OVERLAY //

  /**
   * Builds the drag and drop overlay then adds it to the mod menu.
   * @param camera The camera to use.
   */
  function buildDropOverlay(camera:FlxCamera):Void
  {
    if (ModMenuState.instance == null) return;

    darkness = new FunkinSprite();
    darkness.makeSolidColor(FlxG.width, FlxG.height, FlxColor.BLACK);
    darkness.scrollFactor.set(0, 0);
    darkness.alpha = 0;
    darkness.visible = false;
    darkness.zIndex = DARKNESS_Z_INDEX;
    darkness.camera = camera;
    ModMenuState.instance.add(darkness);

    dropTarget = new FunkinSprite().loadTexture('ui/mods/drop-hover');
    dropTarget.setGraphicSize(FlxG.width * 0.95, FlxG.height * 0.9);
    dropTarget.scrollFactor.set(0, 0);
    dropTarget.updateHitbox();
    dropTarget.x = FlxG.width / 2 - (dropTarget.width / 2);
    dropTarget.y = FlxG.height / 2 - (dropTarget.height / 2);
    dropTarget.visible = false;
    dropTarget.zIndex = darkness.zIndex + 1;
    dropTarget.camera = camera;
    ModMenuState.instance.add(dropTarget);
  }

  /**
   * Reveals the drag and drop overlay.
   */
  public function showDropOverlay():Void
  {
    isHovering = true;
    duration = SHOW_DURATION;
    elapsed = 0;
    animDone = false;

    dropTarget.visible = true;
    darkness.visible = true;
    darkness.alpha = 0;
    dropTarget.alpha = 0;
  }

  /**
   * Hides the drag and drop overlay.
   */
  public function hideDropOverlay():Void
  {
    isHovering = false;
    duration = HIDE_DURATION;
    elapsed = 0;
    animDone = false;
  }

  #if (sys || (js && html5))
  static function isArchiveModExtension(fileName:String):Bool
  {
    if (fileName == null) return false;
    final extension:String = Path.extension(fileName);
    final normalizedExtension = extension.toLowerCase();
    final archiveExtensions = PolymodConfig.archiveModExt ?? ['.zip'];

    for (archiveExtension in archiveExtensions)
    {
      final normalizedArchiveExtension = archiveExtension.toLowerCase();
      final withoutDot = normalizedArchiveExtension.startsWith('.') ? normalizedArchiveExtension.substr(1) : normalizedArchiveExtension;

      if (withoutDot == normalizedExtension) return true;
    }

    return false;
  }
  #end

  // DROPPED FILES //

  /**
   * Installs the dropped zip/folder, rejects it if it is neither.
   * @param file The file to install
   */
  public function installDropped(file:lime.utils.DroppedFile):Void
  {
    #if sys
    if (isArchiveModExtension(file.path))
    {
      installZip(file.path);
    }
    else if (Path.isAbsolute(file.path) && FileUtil.directoryExists(file.path))
    {
      installFolder(file.path);
    }
    else
    {
      showInvalidPrompt();
    }
    #elseif (js && html5)
    if (isArchiveModExtension(file.path))
    {
      file.readFile().onComplete(function(bytes:haxe.io.Bytes)
      {
        if (bytes == null)
        {
          WindowUtil.showError('Failed to load mod', 'Could not read the dropped archive file.');
          return;
        }

        PolymodHandler.addModByBytes(file.path, bytes);
      }).onError(function(error:Dynamic)
      {
          trace('Failed to read dropped archive: $error');
          WindowUtil.showError('Failed to load mod', 'Could not read the dropped archive file. Check logs for details.');
      });
    }
    #end
  }

  /**
   * Installs the zip dropped into the mod folder.
   * @param path The path to the zip to install.
   */
  function installZip(path:String):Void
  {
    final pathInfo:haxe.io.Path = new haxe.io.Path(path);
    final name:String = pathInfo.file;
    final extension:String = pathInfo.ext;

    #if (FEATURE_ONE_CLICK_INSTALL && sys)
    if (OneClickInstallHandler.isInstallerBusy() || (popup.isBlocking() && popup.state != Result))
    if (archiveInstallActive || (popup.isBlocking() && popup.state != Result))
    {
      pendingArchives.push(path);
      trace(' MOD MENU '.bold().bg_orange() + ' Queued dropped archive: ${name}.${extension}');
      return;
    }

    startDroppedArchive(path, name);
    #else
    final destPath:String = '${PolymodHandler.MOD_FOLDER}/${name}.${extension}';

    #if sys
    try
    {
      FileUtil.moveFile(path, destPath);
    }
    catch (e:Dynamic)
    {
      trace(' MOD MENU '.bold().bg_orange() + ' Failed to move file: ' + e);
      openFailedPrompt();
      return;
    }
    #else
    throw "Failed to install mod archive from string path.";
    #end

    startDroppedArchive(path, name);
    #else
    final destPath:String = '${PolymodHandler.MOD_FOLDER}/${name}.${extension}';
    onInstalled();
    #end
  }

  #if (FEATURE_ONE_CLICK_INSTALL && sys)
  function startDroppedArchive(path:String, name:String):Void
  {
    archiveInstallActive = true;
    installCancelled = false;

    popup.showProgress(name, 'Installing...', 0);

    ModInstaller.installArchive(path, name, false, function(ratio:Float):Void
    {
      if (installCancelled) return;

      popup.showProgress(name, 'Installing... ${Math.round(ratio * 100)}%', ratio);
    }, function(paths:Array<String>):Void
    {
      if (installCancelled) return;

      onInstalled();
      finishDroppedArchive(name, null);
    }, function(reason:String):Void
    {
      if (installCancelled) return;

      trace(' MOD MENU '.bold().bg_orange() + ' Failed to install ${name}: ${reason}');
      finishDroppedArchive(name, reason);
    });
  }

  function finishDroppedArchive(name:String, error:Null<String>):Void
  {
    archiveInstallActive = false;
    if (error != null) archiveInstallErrors.push('${name}: ${error}');

    if (pendingArchives.length > 0)
    {
      startNextDroppedArchive();
      return;
    }

    if (archiveInstallErrors.length > 0)
    {
      popup.showResult('Mod Install', archiveInstallErrors.join('\n'));
    }
    else
    {
      popup.showResult(name, 'Installed!');
    }

    archiveInstallErrors = [];
  }

  function startNextDroppedArchive():Void
  {
    if (archiveInstallActive || pendingArchives.length == 0) return;

    final path:Null<String> = pendingArchives.shift();
    if (path == null) return;

    final pathInfo:Path = new Path(path);
    startDroppedArchive(path, pathInfo.file);
  }
  #end

  #if (FEATURE_ONE_CLICK_INSTALL && sys)
  function startDroppedArchive(path:String, name:String):Void
  {
    archiveInstallActive = true;
    OneClickInstallHandler.setActiveInstaller(this);

    showInstallProgress(name, 'Installing...', 0);

    ModInstaller.installArchive(path, name, false, function(ratio:Float):Void
    {
      showInstallProgress(name, 'Installing... ${Math.round(ratio * 100)}%', ratio);
    }, function(paths:Array<String>):Void
    {
      onInstalled();
      finishDroppedArchive(name, null);
    }, function(reason:String):Void
    {
      trace(' MOD MENU '.bold().bg_orange() + ' Failed to install ${name}: ${reason}');
      finishDroppedArchive(name, reason);
    });
  }

  function finishDroppedArchive(name:String, error:Null<String>):Void
  {
    archiveInstallActive = false;
    if (error == null) showInstallResult(name, 'Installed!');
    else showInstallResult('Mod Install Failed', '${name}: ${error}');

    OneClickInstallHandler.onInstallerIdle(this);
  }
  #end

  /**
   * Installs the folder dropped into the mod folder
   * @param path The path to the folder to install.
   */
  function installFolder(path:String):Void
  {
    if (!FileUtil.pathExists(Path.join([path, PolymodConfig.modMetadataFile])))
    {
      openFailedPrompt(true);
      return;
    }

    try
    {
      FileUtil.copyDirectory(path, Path.join([PolymodHandler.MOD_FOLDER, Path.withoutDirectory(path)]));
    }
    catch (e:Dynamic)
    {
      trace(' MOD MENU '.bold().bg_orange() + ' Failed to move folder: ' + e);
      openFailedPrompt(false, true);
      return;
    }

    onInstalled();
  }

  /**
   * Triggers a prompt that tells you the file you dropped isn't supported.
   */
  function showInvalidPrompt():Void
  {
    setInputEnabled(false);

    WindowUtil.showError(
      'Failed to install mod',
      'Only ${(PolymodConfig.archiveModExt ?? ['.zip']).join(", ")} files and mod folders are supported for mod installation.'
    );
  }

  /**
   * Triggers a prompt that tells you installation failed and why.
   * @param metadata Whether its metadata related or not.
   * @param folder Whether its folder related or not.
   */
  function openFailedPrompt(metadata:Bool = false, folder:Bool = false):Void
  {
    var description:String = '';
    if (metadata)
    {
      description = 'Could not find required metadata inside the folder, are you sure this is a mod pack?';
    }
    else if (folder)
    {
      description = 'Could not move the folder to the mods folder. Check the logs for details.';
    }
    else
    {
      description = 'Could not move the .zip file to the mods folder. Check the logs for details.';
    }

    WindowUtil.showError('Failed to install mod', description);
  }

  // ONE-CLICK INSTALL //

  #if FEATURE_ONE_CLICK_INSTALL
  /**
   * Begins the one click install
   * @param request The request to use.
   */
  public function beginOneClick(request:OneClickRequest):Void
  {
    // One at a time. A second link while one is running would fight over the popup.
    if (isInstalling())
    {
      trace(' MOD MENU '.bold().bg_orange() + ' Ignoring a one-click install, one is already in progress.');
      return;
    }

    pendingInstall = null;
    installCancelled = false;
    installActive = true;
    #if sys
    OneClickInstallHandler.setActiveInstaller(this);
    #end

    showInstallBusy('Mod Install', 'Looking this one up on GameBanana...');

    ModInstaller.fetchMetadata(request, function(mod:OneClickMod):Void
    {
      if (installCancelled) return;

      if (ModInstaller.isAlreadyInstalled(mod))
      {
        installActive = false;
        showInstallResult(mod.name, 'Already installed.');
        #if sys
        OneClickInstallHandler.onInstallerIdle(this);
        #end
        return;
      }

      pendingInstall = mod;

      startDownload();

      ModInstaller.downloadIcon(mod, function(bytes:openfl.utils.ByteArray):Void
      {
        if (installCancelled) return;

        setInstallIcon(bytes);
      });
    }, function(reason:String):Void
    {
      if (installCancelled) return;

      pendingInstall = null;
      installActive = false;
      showInstallResult('Mod Install Failed', reason);
      #if sys
      OneClickInstallHandler.onInstallerIdle(this);
      #end
    });
  }

  /**
   * Is a one-click install happening right now or not.
   * @return Bool
   */
  public function isInstalling():Bool
  {
    return installActive || archiveInstallActive;
  }

  /**
   * Sets the queue amount of installs happening in the pop up.
   * @param count How many installs there are.
   */
  public function setQueueCount(count:Int):Void
  {
    #if sys
    OneClickInstallHandler.setInstallQueueCount(count);
    #else
    if (uiAttached) popup.setQueueCount(count);
    #end
  }

  /**
   * Cancels the one click install (if one is happening right now).
   */
  public function cancelOneClick():Void
  {
    if (!installActive && !archiveInstallActive)
    {
      #if sys
      OneClickInstallHandler.cancelActiveInstall();
      #end
      return;
    }
    stop();
    popup.hide();
    #if sys
    startNextDroppedArchive();
    #end
  }

    stop();
    if (uiAttached) popup.hide();
    #if sys
    OneClickInstallHandler.clearInstallProgress();
    OneClickInstallHandler.onInstallerIdle(this);
    #end
  }

  /**
   * Force stop the one click install.
   */
  function stop():Void
  {
    installCancelled = true;
    installActive = false;
    archiveInstallActive = false;
    pendingInstall = null;
    ModInstaller.cancelDownload();
    ModInstaller.cancelInstall();
  }

  /**
   * Starts the download for the one click install.
   */
  function startDownload():Void
  {
    final mod:Null<OneClickMod> = pendingInstall;
    if (mod == null) return;

    // TODO: Could be done better..?? I don't know. Look into it moon. -Moon.

    final credit:String = 'by ${mod.author}  (${formatFilesize(mod.filesize)})';

    var speed:Float = 0;
    var sampleTime:Float = haxe.Timer.stamp();
    var sampleBytes:Int = 0;
    var estimate:String = formatEstimate(0, 0);

    showInstallProgress(mod.name, '${credit}\nDownloading...', 0, estimate);

    ModInstaller.download(mod, function(bytesLoaded:Int, bytesTotal:Int):Void
    {
      if (installCancelled) return;

      final ratio:Float = bytesLoaded / bytesTotal;

      final now:Float = haxe.Timer.stamp();
      final sampleLength:Float = now - sampleTime;

      if (sampleLength >= ESTIMATE_SAMPLE_TIME)
      {
        final current:Float = (bytesLoaded - sampleBytes) / sampleLength;

        speed = speed <= 0 ? current : FlxMath.lerp(speed, current, ESTIMATE_SMOOTHING);
        sampleTime = now;
        sampleBytes = bytesLoaded;

        estimate = formatEstimate(bytesTotal - bytesLoaded, speed);
      }

      showInstallProgress(
        mod.name,
        '${credit}\nDownloading... ${Math.round(ratio * 100)}%\n${formatFilesize(bytesLoaded + 1)} out of ${formatFilesize(bytesTotal)}',
        ratio,
        estimate
      );
    }, function(archivePath:String):Void
    {
      if (installCancelled) return;

      showInstallProgress(mod.name, '${credit}\nInstalling...', 0);

      ModInstaller.install(mod, archivePath, function(ratio:Float):Void
      {
        if (installCancelled) return;

        showInstallProgress(mod.name, '${credit}\nInstalling... ${Math.round(ratio * 100)}%', ratio);
      }, function(paths:Array<String>):Void
      {
        if (installCancelled) return;

        queueRequirements(mod);

        onInstalled();
        installActive = false;
        showInstallResult(mod.name, 'Installed!', null);
        #if sys
        OneClickInstallHandler.onInstallerIdle(this);
        #end
      }, function(reason:String):Void
      {
        if (installCancelled) return;

        installActive = false;
        showInstallResult(mod.name, 'Install failed.\n${reason}');
        #if sys
        OneClickInstallHandler.onInstallerIdle(this);
        #end
      });
    }, function(reason:String):Void
    {
      if (installCancelled) return;

      installActive = false;
      showInstallResult(mod.name, reason);
      #if sys
      OneClickInstallHandler.onInstallerIdle(this);
      #end
    });
  }

  /**
   * Queue-install the requirements for the mod we want to download.
   * @param mod The mod we want to install.
   */
  function queueRequirements(mod:OneClickMod):Void
  {
    final requests:Array<OneClickRequest> = [];

    for (requirement in mod.requirements)
    {
      final request:Null<OneClickRequest> = ModInstaller.requestForRequirement(requirement);

      if (request == null) continue;

      requests.push(request);
    }

    OneClickInstallHandler.enqueueNext(requests);
  }

  /**
   * Describes how long a download has left.
   * @param remaining How many bytes are still to come.
   * @param speed How fast they're arriving, in bytes per second.
   */
  function formatEstimate(remaining:Int, speed:Float):String
  {
    if (speed < 1) return 'Estimating time left...';

    final seconds:Int = Math.ceil(remaining / speed);

    if (seconds < 60) return 'About ${pluralize(seconds, 'second')} left';

    final minutes:Int = Math.floor(seconds / 60);

    if (minutes < 10) return 'About ${joinUnits(minutes, 'minute', seconds % 60, 'second')} left';

    if (minutes < 60) return 'About ${pluralize(minutes, 'minute')} left';

    return 'About ${joinUnits(Math.floor(minutes / 60), 'hour', minutes % 60, 'minute')} left';
  }

  function pluralize(count:Int, unit:String):String
  {
    return count == 1 ? '1 ${unit}' : '${count} ${unit}s';
  }

  function joinUnits(major:Int, majorUnit:String, minor:Int, minorUnit:String):String
  {
    if (minor == 0) return pluralize(major, majorUnit);

    return '${pluralize(major, majorUnit)} ${pluralize(minor, minorUnit)}';
  }

  /**
   * Formats the file size to MB.
   * @param bytes The bytes to format
   * @return String The string once formatted.
   */
  function formatFilesize(bytes:Int):String
  {
    if (bytes <= 0) return '';

    if (bytes < 1024 * 1024) return '${Math.round(bytes / 1024)} KB';

    return '${Math.round(bytes / (1024 * 1024))} MB';
  }

  #end

  /**
   * Destroys the installer.
   * TODO: Make this class a destroyable, maybe.. -Moon.
   */
  public function destroy():Void
  {
    #if FEATURE_ONE_CLICK_INSTALL
    uiAttached = false;
    #if sys
    OneClickInstallHandler.detachInstallPopup(popup);
    #end
    #end
  }

  // Getters / helpers

  function get_topZIndex():Int
  {
    return dropTarget.zIndex;
  }
}
