package com.in4up.dictionary

/**
 * Finite-recovery state for overlay lookup requests (THƯ-50, phản hồi Hub).
 *
 * Trước đây cờ `lookupInFlight` chỉ trở về false khi worker gọi lại
 * success/error. Nếu worker không bao giờ callback (isolate chết/treo trong
 * SQLite), mọi lần tra sau đó bị từ chối mãi tới khi dừng service.
 *
 * Guard này là nguồn sự thật duy nhất cho "đang có một request dang dở":
 *  - [begin] cấp id tăng dần, chỉ một request tại một thời điểm (không chồng
 *    công việc SQLite);
 *  - [complete] chỉ kết thúc đúng request đang chờ (đúng id + đúng thế hệ
 *    worker) — callback trễ của request cũ không đụng vào request mới;
 *  - [timeout] kết thúc request đang chờ VÀ nâng [workerGeneration], báo cho
 *    bên gọi biết phải huỷ worker cũ/tạo mới; mọi callback mang id/thế hệ cũ
 *    từ đó đều bị coi là stale.
 *
 * Thuần Kotlin, không phụ thuộc Android — gọi từ main thread của service và
 * kiểm bằng JVM unit test (`DictBubbleLookupGuardTest`).
 */
class DictBubbleLookupGuard {
    private var nextId = 0
    private var pendingId = 0
    private var generation = 0

    /** True while one request is still waiting for its callback/timeout. */
    val inFlight: Boolean
        get() = pendingId != 0

    /** Current worker generation; captured when a request is issued. */
    val currentWorkerGeneration: Int
        get() = generation

    /**
     * Starts a request and returns its id (> 0), or 0 when another request is
     * already pending (caller phải báo "đang tra" thay vì xếp hàng thêm việc).
     */
    @Synchronized
    fun begin(): Int {
        if (pendingId != 0) return 0
        pendingId = ++nextId
        return pendingId
    }

    /** True chỉ khi (id, generation) chính là request đang chờ. */
    @Synchronized
    fun isCurrent(id: Int, workerGeneration: Int): Boolean =
        pendingId == id && generation == workerGeneration

    /**
     * Kết thúc request khi callback về. Trả false (không đổi trạng thái) cho
     * callback cũ/trễ — đặc biệt sau khi [timeout] đã nâng thế hệ worker.
     */
    @Synchronized
    fun complete(id: Int, workerGeneration: Int): Boolean {
        if (!isCurrent(id, workerGeneration)) return false
        pendingId = 0
        return true
    }

    /**
     * Hết hạn chờ mà không có callback. Trả true đúng một lần cho request
     * đang chờ: pending được xoá (tra lại được ngay sau khi worker mới sẵn
     * sàng) và thế hệ worker tăng (callback cũ bị bỏ qua). Gọi lại với cùng
     * id luôn trả false — không tích luỹ lệnh huỷ/tạo worker.
     */
    @Synchronized
    fun timeout(id: Int, workerGeneration: Int): Boolean {
        if (!isCurrent(id, workerGeneration)) return false
        pendingId = 0
        generation++
        return true
    }

    /** Vô hiệu hoá mọi callback đang chờ (service sắp huỷ). */
    @Synchronized
    fun reset() {
        pendingId = 0
        generation++
    }
}
