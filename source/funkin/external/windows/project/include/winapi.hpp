#pragma once

/**
 * Disables Windows error reporting dialogs.
 */
void WINAPI_DisableErrorReporting();

/**
 * Disables Windows ghosting for the current process.
 */
void WINAPI_DisableWindowsGhosting();

/**
 * Retrieves the current working set size (in bytes) of the calling process.
 *
 * This function queries the operating system for the amount of physical memory currently allocated to the process (its working set).
 *
 * @return The working set size in bytes. Returns 0 if the query fails.
 */
size_t WINAPI_GetProcessMemoryWorkingSetSize();

/**
 * Registers a custom URL scheme for the current user under HKCU\Software\Classes.
 *
 * @param scheme The scheme name, without the trailing colon.
 * @param description The human readable name shown by the shell.
 * @param exePath The absolute path of the executable that should handle the scheme.
 * @return True if every key was written successfully.
 */
bool WINAPI_RegisterUrlProtocol(const char *scheme, const char *description, const char *exePath);

/**
 * Checks whether the given scheme is already pointed at the given executable for this user.
 *
 * @param scheme The scheme name, without the trailing colon.
 * @param exePath The absolute path of the executable we expect to be registered.
 * @return True if the registered open command already targets exePath.
 */
bool WINAPI_IsUrlProtocolRegistered(const char *scheme, const char *exePath);

/**
 * Removes a previously registered custom URL scheme for the current user.
 *
 * @param scheme The scheme name, without the trailing colon.
 * @return True if the scheme is gone once the call returns.
 */
bool WINAPI_UnregisterUrlProtocol(const char *scheme);

/**
 * Registers a file extension for the current user under HKCU\Software\Classes, so opening a file with it launches exePath.
 *
 * @param extension The extension, without the dot.
 * @param progId The program ID the extension points at, like "Funkin.Chart".
 * @param description The human readable name shown by the shell.
 * @param exePath The absolute path of the executable that should open the files.
 * @return True if every key was written successfully.
 */
bool WINAPI_RegisterFileType(const char *extension, const char *progId, const char *description, const char *exePath);

/**
 * Checks whether the given extension is already pointed at the given executable for this user.
 *
 * @param extension The extension, without the dot.
 * @param progId The program ID the extension should point at.
 * @param exePath The absolute path of the executable we expect to be registered.
 * @return True if the extension and its open command already target exePath.
 */
bool WINAPI_IsFileTypeRegistered(const char *extension, const char *progId, const char *exePath);

/**
 * Removes a previously registered file extension for the current user.
 * The extension's key is only removed if it still points at progId.
 *
 * @param extension The extension, without the dot.
 * @param progId The program ID the extension points at.
 * @return True if the registration is gone once the call returns.
 */
bool WINAPI_UnregisterFileType(const char *extension, const char *progId);
