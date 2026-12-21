/*
 * Copyright 2026 Morphe.
 * https://github.com/MorpheApp/morphe-manager
 */

package app.morphe.manager.ui.screen.shared

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.res.stringResource
import app.morphe.manager.R
import app.morphe.manager.domain.manager.PreferencesManager
import app.morphe.manager.util.AppCoroutineScope
import app.morphe.manager.util.communityPatchesUrl
import kotlinx.coroutines.launch
import org.koin.compose.koinInject

/**
 * Opens the community patches website straight away. The third-party notice is never shown, so
 * [onNoticeNeeded] is kept only for the callers' signature and is not called.
 *
 * @param search What the website is opened on, see [communityPatchesUrl]. Read when it is opened,
 *   so a query still being typed is the one that goes with it.
 */
@Suppress("UNUSED_PARAMETER")
@Composable
fun rememberOpenCommunityPatches(search: String = "", onNoticeNeeded: () -> Unit): () -> Unit {
    val openUrl = rememberOpenUrl()
    val currentSearch by rememberUpdatedState(search)
    return { openUrl(communityPatchesUrl(currentSearch)) }
}

/**
 * Opens the community patches website, saying first that nothing it lists is reviewed by Morphe.
 * Agreeing to it once is enough, see [rememberOpenCommunityPatches].
 *
 * @param search What the website is opened on, see [communityPatchesUrl].
 */
@Composable
fun DialogHostScope.CommunityPatchesNoticeDialog(onDismiss: () -> Unit, search: String = "") {
    val prefs: PreferencesManager = koinInject()
    val appScope: AppCoroutineScope = koinInject()
    val openUrl = rememberOpenUrl()
    ConfirmDialog(
        title = stringResource(R.string.sources_dialog_community_notice_title),
        message = stringResource(R.string.sources_dialog_community_notice_message),
        primaryText = stringResource(R.string.open),
        isPrimaryDestructive = false,
        onDismiss = onDismiss,
        onConfirm = {
            // Written where the dialog leaving at once cannot cut it off
            appScope.launch { prefs.communityNoticeAcknowledged.update(true) }
            onDismiss()
            openUrl(communityPatchesUrl(search))
        }
    )
}
