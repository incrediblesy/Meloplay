package com.sy.meloplay.media

import org.junit.Assert.assertEquals
import org.junit.Test

class MediaLibraryPluginPolicyTest {
    @Test
    fun api30AndAboveUsesScopedWriteRequest() {
        assertEquals(
            TagWritePlan.ScopedWriteRequest,
            TagWritePlanPolicy.forSdk(30),
        )
    }

    @Test
    fun api29UsesLegacyRecoverableSecurityPrompt() {
        assertEquals(
            TagWritePlan.LegacyRecoverablePrompt,
            TagWritePlanPolicy.forSdk(29),
        )
    }

    @Test
    fun preApi29UsesDirectEdit() {
        assertEquals(
            TagWritePlan.DirectEdit,
            TagWritePlanPolicy.forSdk(28),
        )
    }
}
