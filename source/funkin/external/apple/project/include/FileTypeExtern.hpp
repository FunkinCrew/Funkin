#pragma once

/**
 * Function pointer type used to deliver an opened file to the Haxe side.
 *
 * @param path The absolute path of the file that was opened, as a null-terminated string.
 */
typedef void (*FileTypeCallback)(const char *path);

/**
 * Registers a document type for this application bundle, so opening a file with that type launches this application.
 *
 * @param typeSuffix The last part of the type's identifier, like "fnfc".
 * @return True if this bundle is the handler once the call returns.
 */
bool Apple_FileType_Register(const char *typeSuffix);

/**
 * Checks whether this application bundle is already the default handler for one of its document types.
 *
 * @param typeSuffix The last part of the type's identifier, like "fnfc".
 * @return True if this bundle currently handles the type.
 */
bool Apple_FileType_IsRegistered(const char *typeSuffix);

/**
 * Claims the apple event that carries opened files, and installs the callback that receives them.
 * Files that arrived before this call are buffered and replayed immediately.
 *
 * @param callback The function to invoke for each opened file.
 */
void Apple_FileType_SetCallback(FileTypeCallback callback);
