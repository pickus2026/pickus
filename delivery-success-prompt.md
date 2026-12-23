# Pickus delivery success screen prompt

Recreate the supplied Pickus delivery completion reference as a polished mobile screen: white background, navy headline, a dimensional golden package with a blue Pickus mark, a floating green success badge, pale blue glow, a rounded order-ID chip with copy action, a cyan-to-blue earnings card, a rounded blue Back to Home button, and a light blue city/rider/road illustration at the bottom.

Use the existing project framework. This application is Flutter: use AnimationController, CustomPainter and a lightweight local Lottie animation. In a React Native project, use Reanimated and Lottie instead; do not migrate the application merely for this screen.

Coordinate one 3-second timeline: package rise and gentle bounce at 0–0.5s; green badge spring, white check stroke and green ripple at 0.5–1.2s; 16 subtle cyan/green/yellow/blue confetti pieces and a short success tone at 1.2–1.8s; headline, confirmation and order ID fade/slide at 1.5–2s; earnings card spring and numeric counters at 2–2.6s; Home button reveal at 2.6–3s. Keep Home accessible and tappable from the first frame. Slowly move the rider along a curved road, progressively reveal a dashed route, and gently bounce the destination pin. Stop motion after the entrance.

Use the confirmed delivery API response for order ID, rider fee and delivery kilometres. Never hardcode example receipt values. Store a per-delivery celebration marker to avoid repeating animation or sound after reopening. Respect reduced-motion settings by immediately showing the complete static receipt without sound/confetti. Respect system sound settings. Preserve upload, delivery completion and API validation. Home must clear the completed delivery navigation stack.

Keep particles and asset size small, isolate painting, target smooth 60 FPS and verify on a real device. Test dynamic values, early Home navigation, repeat visits, reduced motion and narrow layouts. Do not claim device performance without profiling.
