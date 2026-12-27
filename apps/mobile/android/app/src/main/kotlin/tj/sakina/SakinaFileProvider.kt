package tj.sakina

import androidx.core.content.FileProvider

/**
 * Our own name for the provider, so that it cannot collide in the manifest
 * with a provider some library declares under androidx's class.
 */
class SakinaFileProvider : FileProvider()
