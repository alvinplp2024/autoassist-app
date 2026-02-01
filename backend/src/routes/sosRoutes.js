const express = require("express");
const { protect } = require("../middleware/authMiddleware");
const db = require("../config/db");

const router = express.Router();

// 🚨 Create new SOS alert
router.post("/create", protect, async (req, res) => {
  try {
    const userId = req.user.id;
    const { latitude, longitude, reason, request_id } = req.body;

    if (!latitude || !longitude || !reason) {
      return res
        .status(400)
        .json({ success: false, message: "Missing fields" });
    }

    const query = `
      INSERT INTO sos_alerts (user_id, request_id, latitude, longitude, reason)
      VALUES ($1, $2, $3, $4, $5)
      RETURNING *;
    `;

    const { rows } = await db.query(query, [
      userId,
      request_id || null,
      latitude,
      longitude,
      reason,
    ]);

    res.json({ success: true, sos: rows[0] });
  } catch (error) {
    console.error("❌ Error creating SOS alert:", error);
    res.status(500).json({ success: false, message: "Server error" });
  }
});



// ✅ Fetch unresolved SOS alerts for current user
router.get('/my-alerts', protect, async (req, res) => {
  try {
    const userId = req.user.id;

    const query = `
      SELECT id, reason, status, alerted_at, resolved_at
      FROM sos_alerts
      WHERE user_id = $1 AND status != 'resolved'
      ORDER BY alerted_at DESC;
    `;

    const { rows } = await db.query(query, [userId]);

    res.json({ success: true, alerts: rows });
  } catch (error) {
    console.error('❌ Error fetching SOS alerts:', error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});


// 🧩 Get all active SOS alerts (for admin)
router.get("/active", protect, async (req, res) => {
  try {
    const query = `SELECT * FROM sos_alerts WHERE status != 'resolved' ORDER BY alerted_at DESC;`;
    const { rows } = await db.query(query);
    res.json({ success: true, alerts: rows });
  } catch (error) {
    console.error("❌ Error fetching SOS alerts:", error);
    res.status(500).json({ success: false, message: "Server error" });
  }
});

// ✅ Update SOS status (admin action)
router.put("/:id/status", protect, async (req, res) => {
  try {
    const { id } = req.params;
    const { status } = req.body;
    const adminId = req.user.id;

    const validStatuses = ["unresolved", "in_progress", "resolved", "false_alarm"];
    if (!validStatuses.includes(status)) {
      return res.status(400).json({ success: false, message: "Invalid status" });
    }

    const query = `
      UPDATE sos_alerts
      SET status = $1, resolved_by_admin_id = $2, resolved_at = CASE WHEN $1 = 'resolved' THEN NOW() ELSE NULL END
      WHERE id = $3
      RETURNING *;
    `;
    const { rows } = await db.query(query, [status, adminId, id]);

    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: "SOS not found" });
    }

    // 🔔 Notify client via Socket.io (real-time)
    const io = req.app.get("io");
    io.emit("sos_update", rows[0]);

    res.json({ success: true, sos: rows[0] });
  } catch (error) {
    console.error("❌ Error updating SOS status:", error);
    res.status(500).json({ success: false, message: "Server error" });
  }
});


module.exports = router;
