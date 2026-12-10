package funkin.save;

import funkin.save.migrator.RawSaveData_v1_0_0;
import funkin.save.migrator.SaveDataMigrator;
import flixel.util.FlxSave;

/**
 * A bit more of the backend and nitty gritty of FNF's save system
 */
@:access(funkin.save.Save)
class SaveSystem
{
  public function new():Void
  {
  }

  /**
   * Call this to make sure the save data is written to disk.
   */
  public function flush():Void
  {
    FlxG.save.flush();
  }

  public function clearSlot(slot:Int):Save
  {
    FlxG.save.bind(Constants.SAVE_NAME + slot, Constants.SAVE_PATH);

    if (FlxG.save.status == EMPTY) return new Save();

    // Archive the save data just in case.
    // Not reliable but better than nothing.
    var backupSlot:Int = Save.system.archiveBadSaveData(FlxG.save.data);
    trace('[SAVE] Backed up save data from slot ${slot} to recovery slot ${backupSlot}.');

    FlxG.save.flush();
    FlxG.save.erase();
    FlxG.save.bind(Constants.SAVE_NAME + slot, Constants.SAVE_PATH);

    var gameSave:Save = new Save();
    FlxG.save.mergeData(gameSave.data, true);
    return gameSave;
  }

  public function fetchLegacySaveData():Option<RawSaveData_v1_0_0>
  {
    trace("[SAVE] Checking for legacy save data...");
    var legacySave:FlxSave = new FlxSave();
    legacySave.bind(Constants.SAVE_NAME_LEGACY, Constants.SAVE_PATH_LEGACY);

    if (legacySave.isEmpty())
    {
      trace("[SAVE] No legacy save data found.");
      return None;
    }
    else
    {
      trace("[SAVE] Legacy save data found.");
      return Some(cast legacySave.data);
    }
  }

  public function archiveBadSaveData(data:Dynamic):Int
  {
    // We want to save this somewhere so we can try to recover it for the user in the future!
    final RECOVERY_SLOT_START = 1000;
    return writeToAvailableSlot(RECOVERY_SLOT_START, data);
  }

  function writeToAvailableSlot(slot:Int, data:Dynamic):Int
  {
    trace('[SAVE] Finding slot to write data to (starting with ${slot})...');

    var targetSaveData:FlxSave = new FlxSave();
    while (hasSaveDataAtSlot(slot))
    {
      // Keep trying to bind to slots until we find an empty slot.
      trace('[SAVE] Slot ${slot} is taken, continuing...');
      slot++;
    }
    targetSaveData.bind(Constants.SAVE_NAME + slot, Constants.SAVE_PATH);

    trace('[SAVE] Writing data to slot ${slot}...');
    targetSaveData.mergeData(data, true);
    targetSaveData.flush();

    trace('[SAVE] Data written to slot ${slot}!');
    return slot;
  }

  function hasSaveDataAtSlot(slot:Int):Bool
  {
    return flixel.util.FlxSave.exists(Constants.SAVE_NAME + slot, Constants.SAVE_PATH);
  }
}
