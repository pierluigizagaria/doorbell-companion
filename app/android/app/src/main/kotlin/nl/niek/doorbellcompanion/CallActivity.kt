package nl.niek.doorbellcompanion

import android.Manifest
import android.app.Activity
import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.net.ConnectivityManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.SystemClock
import android.text.TextUtils
import android.util.Log
import android.view.GestureDetector
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.PopupMenu
import android.widget.TextView
import android.widget.Toast
import android.window.OnBackInvokedCallback
import android.window.OnBackInvokedDispatcher
import org.webrtc.VideoTrack

class CallActivity : Activity() {
    companion object {
        /** How long Follow motion waits after a drag before it follows again. */
        private const val FOLLOW_RESUME_MS = 4_000L
        /** How long a sharper stream may take to play before the light one stays. */
        private const val UPGRADE_TIMEOUT_MS = 20_000L
        /** Fresh connections a single view may open because its picture froze. */
        private const val MAX_RECOVERIES = 3
        /** Shared by every instance, so a recreated call screen still knows what is in flight. */
        private val pendingActions = PendingActions()
        internal val deepLinkGuard = DeepLinkLaunchGuard()
        private var audioRouteOwner: CallActivity? = null
        @Volatile var activeCall: CallActivity? = null
            private set
    }

    private lateinit var title: TextView
    private lateinit var subtitle: TextView
    private lateinit var answer: CallButton
    private lateinit var muteBtn: CallButton
    private lateinit var dismiss: CallButton
    private lateinit var actionsRow: LinearLayout
    private var actions = emptyList<ActionInfo>()
    private val actionButtons = mutableMapOf<String, TextView>()
    private var actionMenu: PopupMenu? = null

    /**
     * Shows the outcome on this screen's button, whichever call screen started the request:
     * reopening the call while a request is in flight must not leave the new button in the sending state.
     */
    private val actionFinished = PendingActions.Listener { entityId, error ->
        main.post {
            // A screen that is closing leaves the result to the one replacing it, so an error is shown once.
            if (isFinishing || isDestroyed) return@post
            val action = actions.firstOrNull { it.entityId == entityId } ?: return@post
            if (pendingActions.isPending(entityId)) return@post
            val button = actionButtons[entityId]
            if (button != null) {
                if (error == null) button.showStatus(getString(R.string.androidActionDone), "✓")
                else button.showStatus(getString(R.string.androidActionFailed), "✕")
                button.alpha = 1f
                button.isEnabled = false
                button.postDelayed({
                    button.text = action.name
                    button.contentDescription = null
                    button.isEnabled = true
                }, 2000)
            }
            if (error != null || button == null) {
                val result = error ?: getString(R.string.androidActionDone)
                Toast.makeText(this, getString(R.string.androidActionStatus, action.name, result), Toast.LENGTH_LONG).show()
            }
        }
    }
    private lateinit var remoteVideo: VideoTextureView
    private lateinit var snapshotView: ImageView
    private var backCallback: OnBackInvokedCallback? = null
    private lateinit var retryButton: Button
    private val main = Handler(Looper.getMainLooper())
    private var automaticRetryUsed = false
    private var liveTalkbackChecked = false
    private var microphoneRequested = false
    private var retryDeadline = 0L
    private val retryWhenOnline = object : Runnable {
        override fun run() {
            if (isFinishing || isDestroyed) return
            if (getSystemService(ConnectivityManager::class.java).activeNetwork != null) {
                reconnectCamera()
            } else if (SystemClock.elapsedRealtime() < retryDeadline) {
                main.postDelayed(this, 500)
            } else {
                showCameraFailure(getString(R.string.nativeReachFailed))
            }
        }
    }

    private var haRemote: HomeAssistantRemote? = null
    private var remoteTrack: VideoTrack? = null
    // Size of the frames on screen, to tell whether the sharper stream really is sharper.
    private var shownWatch: FrameWatch? = null
    // A sharper stream opened alongside; it carries no audio until it takes over the screen.
    private var upgrade: HomeAssistantRemote? = null
    private var upgradeTrack: VideoTrack? = null
    private var upgradeWatch: FrameWatch? = null
    private var upgradeMustBeSharper = true
    private val upgradeTimeout = Runnable { dropUpgrade("no stable video") }
    private var motion: MotionSink? = null
    private var audioFocusRequest: AudioFocusRequest? = null
    private val focus = CallAudioFocus(::requestAudio, { releaseAudio() }, ::routeAudio)
    private val checkPreview = object : Runnable {
        override fun run() {
            if (focus.playback != CallPlayback.PREVIEW) return
            if (previewAllowed()) {
                main.postDelayed(this, 1000)
            } else {
                focus.stop()
            }
        }
    }
    private var callVisible = false
    private var activeCameraEntityId: String = ""
    private var rendererInitialized = false
    private var firstFrameRendered = false
    private var fillScreen = true
    private lateinit var cropIndicator: CropIndicator
    private var sharedCall: SharedCall? = null
    private data class RetainedCall(val shared: SharedCall?, val retryNeeded: Boolean)
    private val audioRetryNeeded get() = answered && focus.playback == CallPlayback.OFF
    private var answered = false
    // Fresh connections opened because the picture froze, so a broken stream can't loop forever.
    private var recoveries = 0
    private var muted = false
    private var ringId: Long = 0L
    private val backgroundAction get() = CallBackgroundAction.forSession(
        answered, ringId, intent.hasExtra(RingNotification.EXTRA_JOIN_RING),
    )
    private lateinit var doorbellName: String
    private var callStart = SystemClock.elapsedRealtime()
    private var timing = CallTiming.current

    private fun Int.dp(): Int = (this * resources.displayMetrics.density).toInt()

    /** A round icon button with a caption underneath, styled like the system call screen. */
    private inner class CallButton(iconRes: Int, labelRes: Int, color: Int, onClick: () -> Unit) {
        private val icon = ImageView(this@CallActivity).apply {
            setImageResource(iconRes)
            imageTintList = ColorStateList.valueOf(Color.WHITE)
            scaleType = ImageView.ScaleType.CENTER
            background = RippleDrawable(
                ColorStateList.valueOf(Color.argb(70, 255, 255, 255)),
                GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(color)
                },
                null,
            )
            contentDescription = getString(labelRes)
            isClickable = true
            setOnClickListener { onClick() }
        }
        private val caption = TextView(this@CallActivity).apply {
            setText(labelRes)
            textSize = 13f
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            setShadowLayer(6f, 0f, 1f, Color.argb(160, 0, 0, 0))
        }
        val view = LinearLayout(this@CallActivity).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            addView(icon, LinearLayout.LayoutParams(72.dp(), 72.dp()))
            addView(
                caption,
                LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT)
                    .apply { topMargin = 8.dp() }
            )
        }
        var visibility: Int
            get() = view.visibility
            set(value) { view.visibility = value }

        fun update(iconRes: Int, labelRes: Int) {
            icon.setImageResource(iconRes)
            icon.contentDescription = getString(labelRes)
            caption.setText(labelRes)
        }
    }

    private val liveDot = GradientDrawable().apply {
        shape = GradientDrawable.OVAL
        setSize(8, 8)
    }

    private var cameraStatus = ""
    private var cameraLive = false
    private lateinit var resolutionBadge: TextView
    /** The preview is the last frame of the live video rather than Home Assistant's snapshot. */
    private var showingLastFrame = false
    /** How the answered call sounds, as reported by the camera connection. */
    private var audioStatus: HomeAssistantRemote.Status? = null

    private fun setStatus(text: String, live: Boolean = false) {
        cameraStatus = text
        cameraLive = live
        showStatus()
    }

    private fun showStatus() {
        // The pill only appears when something needs attention: video still loading or failing,
        // audio paused, or an answered call where you cannot talk. Live video with two-way audio
        // needs no label.
        val waiting = answered && cameraLive && !focus.audible
        val notice = when {
            !cameraLive -> cameraStatus
            waiting -> getString(R.string.androidLiveAudioPaused)
            answered && audioStatus != null && audioStatus != HomeAssistantRemote.Status.TWO_WAY_AUDIO ->
                getString(audioStatus!!.label)
            else -> ""
        }
        subtitle.text = notice
        subtitle.visibility = if (notice.isEmpty()) View.GONE else View.VISIBLE
        liveDot.setColor(Color.parseColor("#FFB627"))
    }

    /** Shows the quality of the picture being decoded, from its resolution. */
    private fun showResolution(width: Int, height: Int) {
        if (!::resolutionBadge.isInitialized) return
        val label = VideoBadge.label(width, height)
        resolutionBadge.text = label
        resolutionBadge.contentDescription = "$label, ${width}×$height"
        resolutionBadge.visibility = if (label == null) View.GONE else View.VISIBLE
    }

    private fun applyScalingMode() {
        snapshotView.scaleType = if (fillScreen) ImageView.ScaleType.CENTER_CROP else ImageView.ScaleType.FIT_CENTER
        // The view zooms between fit and fill instead of resizing, so the switch never flashes black.
        remoteVideo.setFill(fillScreen, animate = firstFrameRendered)
        // A hand-panned crop starts centered again after fitting the whole picture.
        if (!fillScreen) remoteVideo.setPan(0f, 0f)
        updateMotion()
    }

    private fun updateMotion() {
        val track = remoteTrack?.takeIf {
            fillScreen && firstFrameRendered && HomeAssistantAuth.prefs(this).getBoolean("followMotion", false)
        }
        // Restarting the sink resizes the video and recenters it, so keep one that already follows this track.
        val current = motion
        if (track != null && current != null) {
            // A sharper stream taking over keeps the crop where it was, by hand or following.
            current.moveTo(track)
            return
        }
        // A crop the user placed by hand stays put when following stops.
        current?.close(recenter = !current.manual)
        motion = track?.let { MotionSink(it, remoteVideo) }
    }

    /** Shows the part of the frame on screen on the map, once there is video. */
    private fun showCrop(crop: Crop, aspect: Float) {
        if (!::cropIndicator.isInitialized) return
        if (firstFrameRendered) cropIndicator.show(crop, aspect) else cropIndicator.hide()
    }

    private fun iconFor(action: ActionInfo): Drawable? {
        val chosen = when (HomeAssistantAuth.getActionIcon(this, action.entityId)) {
            "lock_open" -> R.drawable.ic_lock_open
            "lock" -> R.drawable.ic_lock
            "key" -> R.drawable.ic_key
            "door" -> R.drawable.ic_door
            "garage" -> R.drawable.ic_garage
            "gate" -> R.drawable.ic_cover_open
            "light" -> R.drawable.ic_light
            "power" -> R.drawable.ic_power
            "play" -> R.drawable.ic_play
            "touch" -> R.drawable.ic_touch
            "bell" -> R.drawable.ic_bell
            "home" -> R.drawable.ic_home
            else -> null
        }
        if (chosen != null) return getDrawable(chosen)
        MaterialDesignIcons.drawable(this, action.homeIcon, 19.dp())?.let { return it }
        return getDrawable(when (action.domain) {
            "lock" -> R.drawable.ic_lock_open
            "cover" -> R.drawable.ic_cover_open
            "light" -> R.drawable.ic_light
            "switch", "automation" -> R.drawable.ic_power
            "script" -> R.drawable.ic_play
            else -> R.drawable.ic_touch
        })
    }

    private fun shortcut(label: String, icon: Drawable?, onTap: (View) -> Unit) = TextView(this).apply {
        text = label
        textSize = 14f
        setTextColor(Color.WHITE)
        typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        gravity = Gravity.CENTER
        maxLines = 1
        ellipsize = TextUtils.TruncateAt.END
        minHeight = 48.dp()
        setPadding(16.dp(), 6.dp(), 16.dp(), 6.dp())
        icon?.setBounds(0, 0, 19.dp(), 19.dp())
        setCompoundDrawablesRelative(icon, null, null, null)
        compoundDrawablePadding = 8.dp()
        background = RippleDrawable(
            ColorStateList.valueOf(Color.argb(70, 255, 255, 255)),
            GradientDrawable().apply {
                cornerRadius = 32.dp().toFloat()
                setColor(Color.argb(218, 27, 29, 34))
                setStroke(1.dp(), Color.argb(70, 255, 255, 255))
            },
            null,
        )
        isFocusable = true
        setOnClickListener(onTap)
        // Measure the full label before choosing between a second shortcut and More.
        measure(View.MeasureSpec.UNSPECIFIED, View.MeasureSpec.UNSPECIFIED)
    }

    private fun refreshActions() {
        if (!::actionsRow.isInitialized) return
        actions = if (activeCameraEntityId.isEmpty()) emptyList()
        else HomeAssistantAuth.actionsForCamera(this, activeCameraEntityId)
        actionsRow.visibility = if (actions.isEmpty()) View.GONE else View.VISIBLE
        layoutShortcuts()
    }

    private fun layoutShortcuts() {
        actionMenu?.dismiss()
        actionsRow.removeAllViews()
        actionButtons.clear()
        val width = actionsRow.width
        if (actions.isEmpty() || width == 0) return

        fun button(action: ActionInfo) = shortcut(action.name, iconFor(action)) { runAction(action) }
        val first = button(actions.first())
        val gap = 8.dp()
        val second = if (actions.size == 2) button(actions[1]) else null
        val fits = second != null && first.measuredWidth + gap + second.measuredWidth <= width
        val trailing = when {
            actions.size == 1 -> null
            fits -> second
            else -> shortcut(getString(R.string.nativeMore), getDrawable(R.drawable.ic_more), ::showMoreActions)
        }
        val reserved = if (trailing == null) 0 else trailing.measuredWidth + gap
        actionButtons[actions.first().entityId] = first
        val firstWidth = minOf(first.measuredWidth, (width - reserved).coerceAtLeast(0))
        actionsRow.addView(first, firstWidth, LinearLayout.LayoutParams.WRAP_CONTENT)
        if (trailing != null) {
            if (fits) actionButtons[actions[1].entityId] = trailing
            actionsRow.addView(
                trailing,
                LinearLayout.LayoutParams(trailing.measuredWidth, LinearLayout.LayoutParams.WRAP_CONTENT)
                    .apply { marginStart = gap },
            )
        }
        for ((id, view) in actionButtons) {
            if (pendingActions.isPending(id)) showPending(view)
        }
    }

    private fun showMoreActions(anchor: View) {
        val popup = PopupMenu(this, anchor)
        if (Build.VERSION.SDK_INT >= 29) popup.setForceShowIcon(true)
        val iconColor = TextView(this).currentTextColor
        for (action in actions.drop(1)) {
            val pending = pendingActions.isPending(action.entityId)
            val item = popup.menu.add(if (pending) getString(R.string.nativeSendingAction, action.name) else action.name)
            item.icon = iconFor(action)?.mutate()?.apply { setTint(iconColor) }
            item.isEnabled = !pending
            item.setOnMenuItemClickListener { runAction(action); true }
        }
        popup.setOnDismissListener { actionMenu = null }
        actionMenu = popup
        popup.show()
    }

    // Keep short labels (e.g. "Gate") from clipping the result or moving the next shortcut.
    private fun TextView.showStatus(label: String, symbol: String) {
        contentDescription = label
        val available = layoutParams.width - compoundPaddingLeft - compoundPaddingRight
        text = if (paint.measureText(label) <= available) label else symbol
    }

    private fun showPending(button: TextView) {
        button.showStatus(getString(R.string.nativeSending), "…")
        button.isEnabled = false
        button.alpha = 0.65f
    }

    private fun runAction(action: ActionInfo) {
        if (activeCameraEntityId.isBlank() || pendingActions.isPending(action.entityId)) return
        // A new ring can replace the call while the phone is being unlocked.
        val source = ActionSource(activeCameraEntityId, doorbellName)
        // The call shows over the lock screen, so every action needs the phone to be unlocked first,
        // unless the user allowed that action on the lock screen in Settings.
        val keyguard = getSystemService(KeyguardManager::class.java)
        if (keyguard.isKeyguardLocked && !HomeAssistantAuth.allowsLockScreen(this, action.entityId)) {
            keyguard.requestDismissKeyguard(this, object : KeyguardManager.KeyguardDismissCallback() {
                override fun onDismissSucceeded() = sendAction(action, source)
            })
            return
        }
        sendAction(action, source)
    }

    private fun sendAction(action: ActionInfo, source: ActionSource) {
        if (isFinishing || isDestroyed || !isShowingCamera(source.cameraEntityId)) return
        if (!pendingActions.tryStart(action.entityId)) return
        actionButtons[action.entityId]?.let(::showPending)
            ?: Toast.makeText(this, getString(R.string.nativeSendingAction, action.name), Toast.LENGTH_SHORT).show()
        val appContext = applicationContext
        HomeAssistantAuth.ioExecutor.execute {
            val error = try {
                HomeAssistantAuth.runAction(appContext, action.entityId, source)
                null
            } catch (e: Exception) {
                Log.w("DoorbellCompanion", "Action failed: ${e.javaClass.simpleName}")
                e.userError(R.string.androidActionFailedNotice).text(appContext)
            }
            // Every open call screen listening on the shared tracker shows the result, see [actionFinished].
            pendingActions.finish(action.entityId, error)
        }
    }

    private fun dismissCall() {
        sharedCall?.finish()
        sharedCall = null
        if (!answered) {
            if (ringId != 0L) {
                RingNotification.decline(this, ringId)
            } else {
                RingNotification.detachCall(this)
                if (!RingNotification.hasActiveRing()) HomeAssistantPrewarm.cancel()
            }
        } else {
            RingNotification.detachCall(this)
        }
        finish()
    }

    fun finishFromRingEnd() {
        if (answered || isFinishing || isDestroyed) return
        timing?.mark("ring_auto_dismissed")
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        finish()
    }

    fun isShowingCamera(cameraEntityId: String): Boolean =
        activeCameraEntityId.isNotEmpty() && activeCameraEntityId == cameraEntityId

    fun updateUnansweredRing(newRingId: Long, newDoorbellName: String, newCameraEntityId: String? = null) {
        if (answered || isFinishing || isDestroyed) return
        ringId = newRingId
        doorbellName = newDoorbellName
        if (::title.isInitialized) {
            title.text = doorbellName
        }
        if (!newCameraEntityId.isNullOrBlank() && newCameraEntityId != activeCameraEntityId && ::remoteVideo.isInitialized) {
            releaseWebRtcView()
            startHomeAssistantCamera(newCameraEntityId)
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putInt("pid", Process.myPid())
        outState.putBoolean("answered", answered)
        outState.putBoolean("audio_retry_needed", audioRetryNeeded)
        outState.putBoolean("muted", muted)
        outState.putBoolean("microphone_requested", microphoneRequested)
        outState.putLong("ring_id", ringId)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A stale notification must never create a new camera session.
        if (intent.action == CallPlaybackService.RETURN_TO_CALL) {
            if (activeCall == null) stopService(Intent(this, CallPlaybackService::class.java))
            finish()
            return
        }
        pendingActions.addListener(actionFinished)
        val sameProcessState = savedInstanceState?.takeIf { it.getInt("pid", -1) == Process.myPid() }
        val adoptedRing = if (savedInstanceState != null && sameProcessState == null) {
            RingNotification.currentRing() ?: run {
                finish()
                return
            }
        } else {
            null
        }
        ringId = adoptedRing?.ringId
            ?: sameProcessState?.getLong("ring_id", 0L)
            ?: intent.getLongExtra(RingNotification.EXTRA_RING_ID, 0L)
        muted = sameProcessState?.getBoolean("muted")
            ?: (adoptedRing == null && intent.getBooleanExtra("start_muted", false))
        microphoneRequested = sameProcessState?.getBoolean("microphone_requested") == true
        val startAnswered = adoptedRing == null && (
            (sameProcessState?.getBoolean("answered", false) == true) ||
                intent.getBooleanExtra("answer", false)
            )
        if (!startAnswered && ringId != 0L && !RingNotification.attachUnansweredCall(ringId, this)) {
            finish()
            return
        }
        activeCall = this
        deepLinkGuard.onCallCreated()
        callStart = SystemClock.elapsedRealtime()
        timing?.mark("activity_created")
        setShowWhenLocked(true)
        setTurnScreenOn(true)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        if (Build.VERSION.SDK_INT >= 30) {
            window.setDecorFitsSystemWindows(false)
        } else {
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility = (
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
                    View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                    View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                )
        }
        @Suppress("DEPRECATION")
        window.statusBarColor = Color.TRANSPARENT
        @Suppress("DEPRECATION")
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= 28) {
            window.attributes = window.attributes.apply {
                layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }
        if (Build.VERSION.SDK_INT >= 33) {
            backCallback = OnBackInvokedCallback { dismissCall() }.also {
                onBackInvokedDispatcher.registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_DEFAULT, it)
            }
        }

        doorbellName = adoptedRing?.doorbellName?.takeIf { it.isNotBlank() }
            ?: intent.getStringExtra("doorbell_name")?.takeIf { it.isNotBlank() }
            ?: HomeAssistantAuth.prefs(this).getString("last_doorbell_name", null) ?: getString(R.string.nativeDoorbell)

        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.BLACK)
        }

        remoteVideo = VideoTextureView(this).apply {
            onCrop = ::showCrop
            onResolution = { width, height ->
                Log.i("DoorbellCompanion", "HA video ${width}x$height after ${SystemClock.elapsedRealtime() - callStart} ms")
                showResolution(width, height)
            }
        }
        snapshotView = ImageView(this).apply {
            scaleType = ImageView.ScaleType.CENTER_CROP
            visibility = View.GONE
        }

        // The video always fills the screen; fit and fill are a transform inside it.
        root.addView(
            remoteVideo,
            FrameLayout.LayoutParams.MATCH_PARENT,
            FrameLayout.LayoutParams.MATCH_PARENT,
        )
        root.addView(
            snapshotView,
            FrameLayout.LayoutParams.MATCH_PARENT,
            FrameLayout.LayoutParams.MATCH_PARENT,
        )
        root.setOnClickListener {
            fillScreen = !fillScreen
            applyScalingMode()
        }
        // Drag to look around a cropped picture. Follow motion pauses and picks up again after a while.
        val gestures = GestureDetector(this, object : GestureDetector.SimpleOnGestureListener() {
            override fun onDown(e: MotionEvent) = true

            override fun onSingleTapUp(e: MotionEvent) = root.performClick()

            override fun onScroll(first: MotionEvent?, e: MotionEvent, dx: Float, dy: Float): Boolean {
                if (!fillScreen || !firstFrameRendered) return false
                motion?.hold(FOLLOW_RESUME_MS)
                remoteVideo.panBy(-dx, -dy)
                return true
            }
        })
        root.setOnTouchListener { _, event -> gestures.onTouchEvent(event) }

        title = TextView(this).apply {
            text = doorbellName
            textSize = 28f
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            setTextColor(Color.WHITE)
            setShadowLayer(8f, 0f, 2f, Color.argb(180, 0, 0, 0))
            gravity = Gravity.CENTER
            maxLines = 2
        }
        subtitle = TextView(this).apply {
            textSize = 14f
            setTextColor(Color.parseColor("#E6EDF5"))
            gravity = Gravity.CENTER_VERTICAL
            liveDot.setSize(8.dp(), 8.dp())
            setCompoundDrawablesRelativeWithIntrinsicBounds(liveDot, null, null, null)
            compoundDrawablePadding = 8.dp()
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = 999f
                setColor(Color.argb(140, 15, 17, 21))
            }
            setPadding(14.dp(), 6.dp(), 14.dp(), 6.dp())
        }
        setStatus(getString(R.string.nativeConnectingCamera))
        retryButton = Button(this).apply {
            text = getString(R.string.nativeRetry)
            visibility = View.GONE
            setOnClickListener {
                automaticRetryUsed = false
                reconnectCamera()
            }
        }

        val topOverlay = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.argb(185, 0, 0, 0), Color.TRANSPARENT)
            )
            setPadding(20.dp(), 48.dp(), 20.dp(), 28.dp())
            addView(title)
            addView(
                subtitle,
                LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply {
                    topMargin = 10.dp()
                }
            )
            addView(retryButton)
        }

        dismiss = CallButton(R.drawable.ic_call_end, R.string.androidDecline, Color.parseColor("#E5383B")) { dismissCall() }
        muteBtn = CallButton(R.drawable.ic_mic, R.string.nativeMute, Color.argb(110, 255, 255, 255)) { toggleMute() }.apply {
            visibility = View.GONE
        }
        answer = CallButton(R.drawable.ic_call, R.string.androidAnswer, Color.parseColor("#2DB84D")) {
            if (answered) startAnsweredAudio() else answerCall()
        }

        // Equal-weight slots keep Decline on the left and Answer on the right, like the system dialer.
        fun slot() = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)

        val buttonRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            addView(dismiss.view, slot())
            addView(muteBtn.view, slot())
            addView(answer.view, slot())
        }

        actionsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }
        actionsRow.visibility = View.GONE
        actionsRow.addOnLayoutChangeListener { _, left, _, right, _, oldLeft, _, oldRight, _ ->
            // Adding children during the first layout can leave the row at zero height.
            if (right - left != oldRight - oldLeft) actionsRow.post { layoutShortcuts() }
        }

        val bottomOverlay = FrameLayout(this).apply {
            background = GradientDrawable(
                GradientDrawable.Orientation.BOTTOM_TOP,
                intArrayOf(Color.argb(195, 0, 0, 0), Color.TRANSPARENT)
            )
            setPadding(20.dp(), 32.dp(), 20.dp(), 32.dp())
            addView(
                LinearLayout(this@CallActivity).apply {
                    orientation = LinearLayout.VERTICAL
                    addView(
                        actionsRow,
                        LinearLayout.LayoutParams(
                            LinearLayout.LayoutParams.MATCH_PARENT,
                            LinearLayout.LayoutParams.WRAP_CONTENT,
                        ).apply { bottomMargin = 20.dp() },
                    )
                    addView(
                        buttonRow,
                        LinearLayout.LayoutParams(
                            LinearLayout.LayoutParams.MATCH_PARENT,
                            LinearLayout.LayoutParams.WRAP_CONTENT,
                        ),
                    )
                },
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL,
                )
            )
        }

        root.addView(
            topOverlay,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP,
            )
        )
        root.addView(
            bottomOverlay,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM,
            )
        )
        resolutionBadge = TextView(this).apply {
            textSize = 11f
            typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
            letterSpacing = 0.04f
            setTextColor(Color.WHITE)
            background = GradientDrawable().apply {
                cornerRadius = 6.dp().toFloat()
                setColor(Color.argb(140, 15, 17, 21))
            }
            setPadding(7.dp(), 3.dp(), 7.dp(), 3.dp())
            visibility = View.GONE
        }
        root.addView(
            resolutionBadge,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP or Gravity.START,
            ).apply {
                marginStart = 16.dp()
            },
        )
        cropIndicator = CropIndicator(this)
        root.addView(
            cropIndicator,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP or Gravity.END,
            ).apply {
                marginEnd = 16.dp()
            },
        )
        // The badge and the crop map are centered on the doorbell name's capital letters (its first
        // line), whatever the insets and the map's size.
        val capBounds = android.graphics.Rect()
        val alignTopRow = View.OnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
            title.paint.getTextBounds("H", 0, 1, capBounds)
            val line = topOverlay.top + title.top + title.baseline + capBounds.top / 2f
            for (side in listOf(resolutionBadge, cropIndicator)) {
                side.translationY = line - side.top - side.height / 2f
            }
        }
        for (view in listOf(title, resolutionBadge, cropIndicator)) view.addOnLayoutChangeListener(alignTopRow)

        if (Build.VERSION.SDK_INT >= 30) {
            root.setOnApplyWindowInsetsListener { _, insets ->
                val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                topOverlay.setPadding(20.dp(), bars.top + 16.dp(), 20.dp(), 28.dp())
                bottomOverlay.setPadding(20.dp(), 32.dp(), 20.dp(), bars.bottom + 24.dp())
                val endInset = if (root.layoutDirection == View.LAYOUT_DIRECTION_RTL) bars.left else bars.right
                val startInset = if (root.layoutDirection == View.LAYOUT_DIRECTION_RTL) bars.right else bars.left
                (resolutionBadge.layoutParams as FrameLayout.LayoutParams).let { params ->
                    if (params.marginStart != startInset + 16.dp()) {
                        params.marginStart = startInset + 16.dp()
                        resolutionBadge.layoutParams = params
                    }
                }
                (cropIndicator.layoutParams as FrameLayout.LayoutParams).let { params ->
                    if (params.topMargin != bars.top + 16.dp() || params.marginEnd != endInset + 16.dp()) {
                        params.topMargin = bars.top + 16.dp()
                        params.marginEnd = endInset + 16.dp()
                        cropIndicator.layoutParams = params
                    }
                }
                insets
            }
        }

        setContentView(root)

        updateMuteButton()
        val retained = lastNonConfigurationInstance as? RetainedCall
        if (adoptedRing == null && !startAnswered && intent.hasExtra(RingNotification.EXTRA_JOIN_RING)) {
            joinCall(retained?.shared)
            return
        }
        startHomeAssistantCamera(adoptedRing?.cameraEntityId ?: intent.getStringExtra("camera_entity_id"))
        if (startAnswered) {
            val restored = sameProcessState?.getBoolean("answered") == true
            if (restored) {
                sharedCall = retained?.shared
                sharedCall?.elsewhere = ::answeredElsewhere
            }
            // Focus can change after Android saves the stopped activity's state.
            val retryNeeded = retained?.retryNeeded ?: (sameProcessState?.getBoolean("audio_retry_needed") == true)
            answerCall(restored, retryNeeded = restored && retryNeeded)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == CallPlaybackService.RETURN_TO_CALL) return
        // A notification from a previous visitor must never interrupt a newer call.
        if (intent.hasExtra(RingNotification.EXTRA_JOIN_RING)) return
        val incomingRingId = intent.getLongExtra(RingNotification.EXTRA_RING_ID, 0L)
        val incomingAnswer = intent.getBooleanExtra("answer", false)
        val incomingCamera = intent.getStringExtra("camera_entity_id")
        if (incomingRingId != 0L && !RingNotification.isRingActive(incomingRingId)) return
        if (answered && (!incomingAnswer || incomingRingId == 0L)) {
            return
        }
        if (!incomingAnswer && incomingRingId != 0L && !RingNotification.attachUnansweredCall(incomingRingId, this)) {
            if (!answered) finishFromRingEnd()
            return
        }
        sharedCall?.finish()
        sharedCall = null
        // A notification's Answer can reuse a muted View live screen.
        if (!answered || this.intent.getBooleanExtra("start_muted", false)) {
            muted = intent.getBooleanExtra("start_muted", false)
            updateMuteButton()
        }
        setIntent(intent)
        ringId = incomingRingId
        callStart = SystemClock.elapsedRealtime()
        timing = CallTiming.current
        timing?.mark("activity_new_intent")
        doorbellName = intent.getStringExtra("doorbell_name")?.takeIf { it.isNotBlank() }
            ?: HomeAssistantAuth.prefs(this).getString("last_doorbell_name", doorbellName) ?: doorbellName
        if (incomingAnswer) {
            RingNotification.detachCall(this)
            if (!incomingCamera.isNullOrBlank() && incomingCamera != activeCameraEntityId) {
                releaseWebRtcView()
                startHomeAssistantCamera(incomingCamera)
            }
            answerCall()
        } else {
            answered = false
            title.text = doorbellName
            setStatus(getString(R.string.nativeConnectingCamera))
            answer.visibility = View.VISIBLE
            muteBtn.visibility = View.GONE
            dismiss.update(R.drawable.ic_call_end, R.string.androidDecline)
            releaseWebRtcView()
            startHomeAssistantCamera(incomingCamera)
        }
    }

    private fun releaseWebRtcView() {
        main.removeCallbacks(retryWhenOnline)
        automaticRetryUsed = false
        retryButton.visibility = View.GONE
        activeCameraEntityId = ""
        refreshActions()
        if (::resolutionBadge.isInitialized) resolutionBadge.visibility = View.GONE
        showingLastFrame = false
        snapshotView.visibility = View.GONE
        snapshotView.setImageDrawable(null)
        closeCameraConnection()
    }

    private fun closeCameraConnection() {
        dropUpgrade("closed")
        shownWatch?.let { remoteTrack?.removeSink(it) }
        shownWatch = null
        snapshotView.animate().cancel()
        snapshotView.alpha = 1f
        firstFrameRendered = false
        audioStatus = null
        updateMotion()
        if (::cropIndicator.isInitialized) cropIndicator.hide()
        val previous = haRemote
        if (!answered) focus.stop()
        haRemote = null
        remoteTrack?.removeSink(remoteVideo)
        remoteTrack = null
        previous?.close()
        muteBtn.visibility = View.GONE
        if (rendererInitialized) {
            remoteVideo.release()
            rendererInitialized = false
        }
    }

    private fun showCameraFailure(message: String, canRetry: Boolean = true) {
        setStatus(message)
        retryButton.visibility = if (canRetry) View.VISIBLE else View.GONE
    }

    private fun onCameraFailure(failure: HomeAssistantRemote.Failure) {
        timing?.mark("camera_connection_failed", "retryable=${failure.retryable} sign_in_required=${failure.requiresSignIn}")
        if (snapshotView.drawable != null) snapshotView.visibility = View.VISIBLE
        closeCameraConnection()
        if (!failure.retryable || automaticRetryUsed) {
            showCameraFailure(getString(failure.label), canRetry = !failure.requiresSignIn)
            return
        }
        automaticRetryUsed = true
        setStatus(getString(R.string.nativeReconnectingCamera))
        retryDeadline = SystemClock.elapsedRealtime() + 15_000
        main.postDelayed(retryWhenOnline, 1_000)
    }

    private fun reconnectCamera() {
        callStart = SystemClock.elapsedRealtime()
        timing?.mark("camera_reconnect_start")
        retryButton.visibility = View.GONE
        setStatus(getString(R.string.nativeReconnectingCamera))
        startHomeAssistantCamera(activeCameraEntityId, usePrewarm = false)
    }

    private fun startHomeAssistantCamera(intentCameraId: String?, usePrewarm: Boolean = true) {
        if (!HomeAssistantAuth.isConfigured(this)) {
            setStatus(getString(R.string.nativeSignInFirst))
            return
        }
        val prefs = HomeAssistantAuth.prefs(this)
        val entityId = intentCameraId?.takeIf { it.isNotBlank() }
            ?: prefs.getString("last_ha_camera", null)?.takeIf { it.isNotBlank() }
            ?: HomeAssistantAuth.resolveCameraForPush(this, emptyMap()).first
        if (entityId == null) {
            setStatus(getString(R.string.androidNoCameraSelected))
            return
        }
        activeCameraEntityId = entityId
        refreshActions()

        WebRtcEngine.ensureReady(applicationContext)
        val prewarmed = if (usePrewarm) HomeAssistantPrewarm.take(entityId) else null
        // The light stream shows first; a sharper one opens alongside and takes over once it plays.
        val plan = if (prewarmed == null) HomeAssistantAuth.streamPlan(this, entityId) else null
        val connection = prewarmed?.first ?: HomeAssistantRemote(applicationContext, entityId, stream = plan?.first)
        val sharper = if (prewarmed != null) {
            prewarmed.second
        } else {
            plan?.upgrade?.let { HomeAssistantRemote(applicationContext, entityId, stream = it, loadsSnapshot = false) }
        }
        haRemote = connection
        fun isCurrent() = !isDestroyed && !isFinishing && haRemote === connection
        showLastFrame(entityId, connection)

        remoteVideo.init(WebRtcEngine.egl.eglBaseContext)
        // EglRenderer can report a first frame before queuing the draw.
        // A zero-scale listener runs once after the buffer swap without reading back a bitmap.
        remoteVideo.addFrameListener({
            remoteVideo.postOnAnimation {
                if (!isCurrent()) return@postOnAnimation
                firstFrameRendered = true
                timing?.mark("first_frame_rendered")
                val ms = SystemClock.elapsedRealtime() - callStart
                Log.i("DoorbellCompanion", "HA video first frame after $ms ms")
                if (snapshotView.visibility == View.VISIBLE) {
                    snapshotView.animate().alpha(0f).setDuration(120).withEndAction {
                        snapshotView.visibility = View.GONE
                        snapshotView.alpha = 1f
                    }.start()
                }
                updateMotion()
                remoteVideo.refresh()
                setStatus("", live = true)
            }
        }, 0f)
        rendererInitialized = true
        applyScalingMode()

        attachCallListeners(connection)

        if (!isCurrent()) return
        if (!liveTalkbackChecked && ringId == 0L && !intent.hasExtra(RingNotification.EXTRA_JOIN_RING)) {
            connection.refreshTalkback { supported ->
                runOnUiThread {
                    if (!isCurrent() || ringId != 0L) return@runOnUiThread
                    liveTalkbackChecked = true
                    HomeAssistantAuth.saveTwoWayAudio(this, connection.streamCameraId, supported)
                    if (supported == connection.talkback) return@runOnUiThread
                    // Audio direction is fixed in the offer. Rebuild once without answering again.
                    closeCameraConnection()
                    reconnectCamera()
                }
            }
        }
        updateListening()
        if (answered) answerCamera()
        if (prewarmed == null) {
            connection.connect()
        } else {
            timing?.mark("ha_used_prewarmed_session")
        }
        sharper?.let { startUpgrade(it, connect = prewarmed == null) }
    }

    /** Routes [connection]'s video, audio and status to this screen while it is [haRemote]. */
    private fun attachCallListeners(connection: HomeAssistantRemote) {
        fun isCurrent() = !isDestroyed && !isFinishing && haRemote === connection
        connection.onVideoStall = { if (isCurrent()) recoverVideo(connection) }
        val currentRingId = ringId
        connection.attachListeners(
            audioListener = {
                runOnUiThread { if (isCurrent() && !answered) updateListening() }
            },
            videoListener = { track ->
                runOnUiThread {
                    if (isCurrent() && rendererInitialized) {
                        remoteTrack?.removeSink(remoteVideo)
                        shownWatch?.let { remoteTrack?.removeSink(it) }
                        remoteTrack = track
                        track.addSink(remoteVideo)
                        shownWatch = FrameWatch().also(track::addSink)
                        updateMotion()
                        if (!firstFrameRendered && snapshotView.visibility != View.VISIBLE) {
                            setStatus(getString(R.string.androidStartingVideo))
                        }
                    }
                }
            },
            statusListener = { status ->
                runOnUiThread {
                    if (!isCurrent()) return@runOnUiThread
                    if (status.connected) {
                        audioStatus = status
                        showStatus()
                    } else if (!firstFrameRendered) {
                        // Once video plays, a stream taking over replays its own early "connecting"
                        // status; the picture on screen is already live, so keep the pill clear.
                        setStatus(getString(status.label))
                    }
                }
            },
            failureListener = { failure ->
                runOnUiThread {
                    if (isCurrent()) onCameraFailure(failure)
                }
            },
            micStateListener = { micActive ->
                runOnUiThread {
                    if (isCurrent() && answered) {
                        muteBtn.visibility = if (micActive) View.VISIBLE else View.GONE
                    }
                }
            },
            snapshotListener = { bitmap ->
                runOnUiThread {
                    if (!isCurrent()) return@runOnUiThread
                    // The last frame of the live video beats Home Assistant's camera snapshot.
                    if (showingLastFrame) return@runOnUiThread
                    snapshotView.setImageBitmap(bitmap)
                    if (!firstFrameRendered) {
                        val ms = SystemClock.elapsedRealtime() - callStart
                        timing?.mark("snapshot_rendered")
                        snapshotView.visibility = View.VISIBLE
                        Log.i("DoorbellCompanion", "HA snapshot after $ms ms")
                        setStatus(getString(R.string.androidConnectingVideo))
                    }
                }
            },
            ringSnapshotListener = if (!answered && currentRingId != 0L) {
                { bitmap -> RingNotification.recordSnapshot(currentRingId, bitmap) }
            } else {
                null
            },
        )
        ringFrameListener()?.let { connection.liveFrameListener = it }
    }

    /** While ringing, frames from the live video become the missed-call picture. */
    private fun ringFrameListener(): ((android.graphics.Bitmap) -> Unit)? {
        val ring = ringId.takeIf { it != 0L && !answered } ?: return null
        return { frame -> RingNotification.recordSnapshot(ring, frame, live = true) }
    }

    /**
     * Shows the last frame of the live video saved for [doorbellCamera], from an earlier view or this
     * ring, until the video plays: it is fresher and sharper than Home Assistant's camera snapshot.
     */
    private fun showLastFrame(doorbellCamera: String, connection: HomeAssistantRemote) {
        val context = applicationContext
        HomeAssistantAuth.ioExecutor.execute {
            val frame = LiveFrame.load(context, doorbellCamera) ?: return@execute
            runOnUiThread {
                if (isDestroyed || isFinishing || haRemote !== connection || firstFrameRendered) return@runOnUiThread
                showingLastFrame = true
                snapshotView.setImageBitmap(frame)
                snapshotView.visibility = View.VISIBLE
                Log.i("DoorbellCompanion", "Last frame after ${SystemClock.elapsedRealtime() - callStart} ms")
                setStatus(getString(R.string.androidConnectingVideo))
            }
        }
    }

    /**
     * Plays [sharper] off screen, with no audio either way, and switches to it once its frames keep
     * coming. Only one connection ever carries the microphone: two would mix at the doorbell.
     */
    private fun startUpgrade(sharper: HomeAssistantRemote, connect: Boolean, requireSharper: Boolean = true) {
        upgrade = sharper
        ringFrameListener()?.let { sharper.liveFrameListener = it }
        upgradeMustBeSharper = requireSharper
        sharper.onVideoStall = { if (upgrade === sharper) dropUpgrade("stalled") }
        sharper.attachListeners(
            videoListener = { track ->
                runOnUiThread {
                    if (upgrade !== sharper || upgradeTrack === track) return@runOnUiThread
                    upgradeWatch?.let { upgradeTrack?.removeSink(it) }
                    upgradeTrack = track
                    upgradeWatch = FrameWatch { width, height ->
                        runOnUiThread { promoteUpgrade(sharper, width * height) }
                    }.also(track::addSink)
                    // Warmed up while ringing and already playing steadily: show it straight away.
                    sharper.steadyPixels().takeIf { it > 0 }?.let { promoteUpgrade(sharper, it) }
                }
            },
            audioListener = {},
            statusListener = {},
            failureListener = { runOnUiThread { if (upgrade === sharper) dropUpgrade("failed") } },
        )
        main.removeCallbacks(upgradeTimeout)
        main.postDelayed(upgradeTimeout, UPGRADE_TIMEOUT_MS)
        if (connect) sharper.connect()
    }

    private fun promoteUpgrade(sharper: HomeAssistantRemote, pixels: Int) {
        if (upgrade !== sharper || isDestroyed || isFinishing || !rendererInitialized) return
        // A sharp camera that fell back to its light picture gains nothing.
        if (upgradeMustBeSharper && pixels <= (shownWatch?.pixels ?: 0)) {
            dropUpgrade("not sharper")
            return
        }
        main.removeCallbacks(upgradeTimeout)
        upgradeWatch?.let { upgradeTrack?.removeSink(it) }
        upgrade = null
        upgradeTrack = null
        upgradeWatch = null
        timing?.mark("upgrade_shown", "entity=${sharper.streamCameraId}")
        Log.i("DoorbellCompanion", "Switched to ${sharper.streamCameraId} after ${SystemClock.elapsedRealtime() - callStart} ms")
        // Close the light stream first so its microphone is gone before the sharp one gets it.
        val previous = haRemote
        // Detach from the light track while it is still alive; the last frame stays on screen.
        shownWatch?.let { remoteTrack?.removeSink(it) }
        shownWatch = null
        remoteTrack?.removeSink(remoteVideo)
        remoteTrack = null
        haRemote = sharper
        updateMotion()
        previous?.close()
        // Replays the sharp stream's track, status and microphone state onto this screen.
        attachCallListeners(sharper)
        updateListening()
        if (answered) answerCamera()
    }

    /**
     * The picture on screen froze although the connection is up. A fresh connection to the same
     * stream opens alongside and takes over once it plays; until then the last frame and the call's
     * audio stay as they are.
     */
    private fun recoverVideo(frozen: HomeAssistantRemote) {
        if (upgrade != null || recoveries >= MAX_RECOVERIES || isDestroyed || isFinishing) return
        recoveries++
        timing?.mark("video_recovery_start", "entity=${frozen.streamCameraId}")
        Log.i("DoorbellCompanion", "Reopening ${frozen.streamCameraId} after the picture froze")
        val fresh = HomeAssistantRemote(applicationContext, frozen.cameraEntityId, stream = frozen.streamCameraId, loadsSnapshot = false)
        startUpgrade(fresh, connect = true, requireSharper = false)
    }

    private fun dropUpgrade(reason: String) {
        main.removeCallbacks(upgradeTimeout)
        val sharper = upgrade ?: return
        Log.i("DoorbellCompanion", "Staying on ${haRemote?.streamCameraId}: ${sharper.streamCameraId} $reason")
        upgradeWatch?.let { upgradeTrack?.removeSink(it) }
        upgrade = null
        upgradeTrack = null
        upgradeWatch = null
        sharper.close()
    }

    private fun toggleMute() {
        val remote = haRemote ?: return
        muted = !muted
        remote.setMicMuted(muted)
        updateMuteButton()
    }

    private fun updateMuteButton() {
        muteBtn.update(
            if (muted) R.drawable.ic_mic_off else R.drawable.ic_mic,
            if (muted) R.string.nativeUnmute else R.string.nativeMute,
        )
    }

    override fun onStart() {
        super.onStart()
        callVisible = true
        updateListening()
    }

    override fun onStop() {
        callVisible = false
        when (backgroundAction) {
            CallBackgroundAction.SILENCE_PREVIEW -> updateListening()
            CallBackgroundAction.END_SESSION -> if (!isChangingConfigurations && !isFinishing) {
                focus.stop()
                dismissCall()
            }
            CallBackgroundAction.KEEP_PLAYING -> Unit
        }
        super.onStop()
    }

    private fun previewAllowed(): Boolean {
        val audio = getSystemService(AudioManager::class.java)
        val throughDnd = RingNotification.ringsThroughDnd(this)
        return CallPlayback.previewAllowed(
            ringerMode = RingNotification.effectiveRingerMode(this, throughDnd),
            hasRingtone = RingNotification.ringtoneUri(this) != null,
            filter = getSystemService(NotificationManager::class.java).currentInterruptionFilter,
            throughDnd = throughDnd,
            audioMode = audio.mode,
            musicActive = audio.isMusicActive,
        )
    }

    private fun updateListening() {
        val requested = CallPlayback.requested(
            answered, callVisible, haRemote?.hasVisitorAudio() == true, ::previewAllowed,
        )
        focus.refresh(requested)
        // A reconnected peer also needs the current state when focus didn't change.
        haRemote?.setListening(focus.audible)
        updateAudioControls()
    }

    private fun startAnsweredAudio() {
        focus.answerOrRetry()
        haRemote?.setListening(focus.audible)
        updateAudioControls()
    }

    private fun updateAudioControls() {
        if (!answered) return
        showStatus()
        if (focus.playback == CallPlayback.OFF) {
            answer.update(R.drawable.ic_call, R.string.androidRetryAudio)
            answer.visibility = View.VISIBLE
        } else {
            answer.visibility = View.GONE
        }
    }

    private fun requestAudio(requested: CallPlayback): Int {
        val audio = getSystemService(AudioManager::class.java)
        val preview = requested == CallPlayback.PREVIEW
        val gain = if (preview) AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK else AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
        lateinit var focusReq: AudioFocusRequest
        focusReq = AudioFocusRequest.Builder(gain)
            .setAcceptsDelayedFocusGain(!preview)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            .setOnAudioFocusChangeListener({ change ->
                if (audioFocusRequest !== focusReq) return@setOnAudioFocusChangeListener
                focus.onChange(change)
                haRemote?.setListening(focus.audible)
                updateAudioControls()
            }, main)
            .build()
        val result = audio.requestAudioFocus(focusReq)
        if (result != AudioManager.AUDIOFOCUS_REQUEST_FAILED) audioFocusRequest = focusReq
        if (result == AudioManager.AUDIOFOCUS_REQUEST_DELAYED) {
            Toast.makeText(this, R.string.androidWaitingForAudio, Toast.LENGTH_SHORT).show()
        }
        return result
    }

    private fun routeAudio(playback: CallPlayback, enabled: Boolean) {
        val audio = getSystemService(AudioManager::class.java)
        if (!enabled) {
            haRemote?.setListening(false)
            main.removeCallbacks(checkPreview)
            // A replacement activity may already have routed its own audio before our onStop.
            if (audioRouteOwner !== this) return
            audioRouteOwner = null
            if (Build.VERSION.SDK_INT >= 31) {
                audio.clearCommunicationDevice()
            } else {
                @Suppress("DEPRECATION")
                audio.isSpeakerphoneOn = false
            }
            if (playback == CallPlayback.ANSWERED) audio.mode = AudioManager.MODE_NORMAL
            return
        }
        audioRouteOwner = this
        if (playback == CallPlayback.PREVIEW) {
            // DND changes aren't broadcast to apps without notification policy access.
            main.postDelayed(checkPreview, 1000)
        } else {
            audio.mode = AudioManager.MODE_IN_COMMUNICATION
        }
        if (Build.VERSION.SDK_INT >= 31) {
            val devices = audio.availableCommunicationDevices
            val preferredHeadset = devices.firstOrNull {
                it.type == AudioDeviceInfo.TYPE_BLE_HEADSET ||
                    it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
                    it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                    it.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
                    it.type == AudioDeviceInfo.TYPE_USB_HEADSET
            }
            val target = preferredHeadset ?: devices.firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
            if (target != null) audio.setCommunicationDevice(target)
        } else {
            val hasExternalAudio = audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS).any {
                it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
                    it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                    it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                    it.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
                    it.type == AudioDeviceInfo.TYPE_USB_HEADSET
            }
            @Suppress("DEPRECATION")
            audio.isSpeakerphoneOn = !hasExternalAudio
        }
    }

    private fun releaseAudio() {
        val request = audioFocusRequest ?: return
        audioFocusRequest = null
        getSystemService(AudioManager::class.java).abandonAudioFocusRequest(request)
    }

    override fun onRetainNonConfigurationInstance(): Any = RetainedCall(sharedCall, audioRetryNeeded)

    internal fun acceptSharedCall(call: SharedCall) {
        sharedCall = call
        call.elsewhere = ::answeredElsewhere
        call.answer()
    }

    private fun joinCall(restored: SharedCall?) {
        val notificationId = intent.getIntExtra(RingNotification.EXTRA_JOIN_NOTIFICATION, 0)
        if (notificationId != 0) getSystemService(NotificationManager::class.java).cancel(notificationId)
        val ring = intent.getStringExtra(RingNotification.EXTRA_JOIN_RING).orEmpty()
        val camera = intent.getStringExtra("camera_entity_id")
        if (!ring.matches(Regex("r[0-9]{26}")) || camera == null || RingNotification.hasActiveRing() ||
            HomeAssistantAuth.isPendingDisconnect(this) ||
            HomeAssistantAuth.getEnabledDoorbells(this).none { it.cameraEntityId == camera }
        ) {
            restored?.finish()
            joinUnavailable()
            return
        }
        answer.visibility = View.GONE
        dismiss.update(R.drawable.ic_call_end, R.string.nativeCancel)
        setStatus(getString(R.string.androidJoiningCall))
        val call = restored ?: SharedCall(applicationContext, ring, camera, joining = true)
        sharedCall = call
        call.joinResult = { accepted ->
            if (!accepted) {
                sharedCall = null
                joinUnavailable()
            } else if (isFinishing || isDestroyed || RingNotification.hasActiveRing()) {
                main.post { call.finish() }
                finish()
            } else {
                startHomeAssistantCamera(camera, usePrewarm = false)
                answerCall()
            }
        }
        if (restored == null) call.start()
    }

    private fun joinUnavailable() {
        Toast.makeText(this, R.string.nativeCallUnavailable, Toast.LENGTH_SHORT).show()
        finish()
    }

    private fun answeredElsewhere(active: Boolean) {
        val join = sharedCall.takeIf { active }
        sharedCall = null
        if (isFinishing || isDestroyed) return
        RingNotification.showCallResult(this, doorbellName, null, elsewhere = true, join = join)
        finish()
    }

    private fun answerCamera() {
        val connection = haRemote
        val hasMic = checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
        connection?.setMicMuted(muted)
        connection?.answer(hasMic)
        val needsPermission = shouldRequestMicrophone(hasMic, microphoneRequested, connection?.talkback) {
            HomeAssistantAuth.supportsTwoWayAudio(this, connection?.streamCameraId ?: activeCameraEntityId)
        }
        if (!needsPermission) return
        microphoneRequested = true
        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 101)
    }

    private fun answerCall(restored: Boolean = false, retryNeeded: Boolean = false) {
        RingNotification.detachCall(this)
        if (!restored && ringId != 0L && !RingNotification.answer(ringId, this)) {
            finishFromRingEnd()
            return
        }
        HomeAssistantPrewarm.cancel()
        if (!answered) timing?.mark("answered")
        answered = true
        if (backgroundAction == CallBackgroundAction.KEEP_PLAYING) {
            try {
                startForegroundService(Intent(this, CallPlaybackService::class.java))
            } catch (e: RuntimeException) {
                Log.w("DoorbellCompanion", "Could not keep call audio active in background", e)
            }
        }
        showStatus()
        // A new notification's Answer can reuse this activity after focus loss.
        // A restored activity must preserve the user's pending Retry audio instead.
        if (retryNeeded) updateAudioControls() else startAnsweredAudio()
        answerCamera()
        title.text = doorbellName
        muteBtn.visibility = if (haRemote?.isMicAttached() == true) View.VISIBLE else View.GONE
        dismiss.update(R.drawable.ic_call_end, R.string.androidHangUp)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 101 && grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED && answered) {
            haRemote?.answer(true)
        }
    }

    override fun onDestroy() {
        if (backgroundAction == CallBackgroundAction.KEEP_PLAYING) {
            stopService(Intent(this, CallPlaybackService::class.java))
        }
        if (activeCall === this) {
            activeCall = null
            deepLinkGuard.onCallDestroyed()
        }
        pendingActions.removeListener(actionFinished)
        timing?.mark("activity_destroyed")
        if (Build.VERSION.SDK_INT >= 33) {
            backCallback?.let { onBackInvokedDispatcher.unregisterOnBackInvokedCallback(it) }
        }
        RingNotification.detachCall(this)
        if (isFinishing) sharedCall?.finish()
        if (isFinishing && !answered) {
            val stopped = RingNotification.stopIfCurrent(this, ringId)
            if (stopped || (ringId == 0L && !RingNotification.hasActiveRing())) {
                HomeAssistantPrewarm.cancel()
            }
        }
        if (::remoteVideo.isInitialized) {
            releaseWebRtcView()
        }
        focus.stop()
        super.onDestroy()
    }

    @Deprecated("Deprecated in Android")
    override fun onBackPressed() {
        dismissCall()
    }
}
