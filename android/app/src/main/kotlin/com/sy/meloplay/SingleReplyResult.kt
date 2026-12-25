package com.sy.meloplay

import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Wraps a [MethodChannel.Result] so exactly one reply can ever be delivered.
 *
 * Pending activity/plugin operations may be settled during destruction or
 * disposal while an in-flight worker still completes later; without this guard
 * the second reply would throw "Reply already submitted" or leave a Dart future
 * unresolved depending on which path wins the race.
 */
internal class SingleReplyResult(
    private val delegate: MethodChannel.Result,
) : MethodChannel.Result {
    private val replied = AtomicBoolean(false)

    override fun success(result: Any?) {
        if (replied.compareAndSet(false, true)) {
            delegate.success(result)
        }
    }

    override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
        if (replied.compareAndSet(false, true)) {
            delegate.error(errorCode, errorMessage, errorDetails)
        }
    }

    override fun notImplemented() {
        if (replied.compareAndSet(false, true)) {
            delegate.notImplemented()
        }
    }
}
