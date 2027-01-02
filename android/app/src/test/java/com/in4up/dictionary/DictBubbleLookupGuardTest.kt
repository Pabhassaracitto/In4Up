package com.in4up.dictionary

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * THƯ-50 (phản hồi Hub) — hành vi phục hồi hữu hạn của request tra từ overlay.
 *
 * Chạy qua `:app:testDebugUnitTest` khi có job Gradle test (xem
 * `testImplementation junit` trong build.gradle.kts). Các ca cần UI/menu hệ
 * thống thật (kéo banner toàn cục, TalkBack) vẫn thuộc QA beta tổng hợp.
 */
class DictBubbleLookupGuardTest {

    @Test
    fun beginHandsOutIncreasingIdsAndRefusesASecondPendingRequest() {
        val guard = DictBubbleLookupGuard()
        assertFalse(guard.inFlight)

        val first = guard.begin()
        assertTrue(first > 0)
        assertTrue(guard.inFlight)

        // Không chồng công việc SQLite: request thứ hai bị từ chối.
        assertEquals(0, guard.begin())

        val gen = guard.currentWorkerGeneration
        assertTrue(guard.complete(first, gen))
        assertFalse(guard.inFlight)

        val second = guard.begin()
        assertTrue(second > first)
    }

    @Test
    fun timeoutWithoutCallbackFreesTheSlotAndBumpsWorkerGeneration() {
        val guard = DictBubbleLookupGuard()
        val id = guard.begin()
        val gen = guard.currentWorkerGeneration

        // Worker không bao giờ callback: timeout phải mở khoá và nâng thế hệ
        // để caller huỷ/tạo lại worker — tra lại không bị kẹt mãi.
        assertTrue(guard.timeout(id, gen))
        assertFalse(guard.inFlight)
        assertEquals(gen + 1, guard.currentWorkerGeneration)

        // Timeout lặp lại với cùng id là no-op (không tích luỹ lệnh restart).
        assertFalse(guard.timeout(id, gen))

        // Request mới chạy trên thế hệ worker mới.
        val next = guard.begin()
        assertTrue(next > id)
        assertTrue(guard.isCurrent(next, guard.currentWorkerGeneration))
    }

    @Test
    fun lateCallbackAfterTimeoutIsIgnoredAndKeepsNewRequestPending() {
        val guard = DictBubbleLookupGuard()
        val first = guard.begin()
        val firstGen = guard.currentWorkerGeneration
        assertTrue(guard.timeout(first, firstGen))

        val second = guard.begin()
        val secondGen = guard.currentWorkerGeneration

        // Callback cũ đến trễ (cả success lẫn error đều qua complete()):
        // không được kết thúc request đang chờ của thế hệ mới.
        assertFalse(guard.complete(first, firstGen))
        assertTrue(guard.inFlight)
        assertTrue(guard.isCurrent(second, secondGen))

        assertTrue(guard.complete(second, secondGen))
        assertFalse(guard.inFlight)
    }

    @Test
    fun staleCompleteWithWrongGenerationNeverClearsPendingRequest() {
        val guard = DictBubbleLookupGuard()
        val id = guard.begin()
        val gen = guard.currentWorkerGeneration

        assertFalse(guard.complete(id, gen + 1))
        assertFalse(guard.complete(id + 1, gen))
        assertTrue(guard.inFlight)

        assertTrue(guard.complete(id, gen))
        assertFalse(guard.inFlight)
    }

    @Test
    fun errorCompletionFreesSlotSoUserCanRetry() {
        val guard = DictBubbleLookupGuard()
        val id = guard.begin()
        val gen = guard.currentWorkerGeneration

        assertTrue(guard.complete(id, gen))
        assertFalse(guard.inFlight)
        assertTrue(guard.begin() > id)
    }

    @Test
    fun resetInvalidatesPendingCallback() {
        val guard = DictBubbleLookupGuard()
        val id = guard.begin()
        val gen = guard.currentWorkerGeneration

        guard.reset()
        assertFalse(guard.inFlight)
        assertFalse(guard.complete(id, gen))
        assertFalse(guard.timeout(id, gen))
        assertTrue(guard.begin() > id)
    }
}
