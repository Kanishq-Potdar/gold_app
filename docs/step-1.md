# Step 1 preview

From the repository root, run these commands with Flutter installed:

```powershell
cd app
flutter pub get
flutter analyze
flutter run -d chrome
```

1. Open at a phone-sized viewport, such as 390 × 844. Home opens on Gold 22K and shows both other metal cards. Every rate on this screen is a sample.
2. Switch through 24K, 18K and 14K. The selected chip and sample price should update together.
3. Tap Silver, then Platinum. The same rate screen changes tint and price. Silver shows 999 fine and Platinum shows Pt999 fine. Return to Gold and check that the selected gold purity is retained.
4. Open Calculator and Tools, then return to Home. The tabs are navigation placeholders. Try a narrow viewport and larger text to check that cards and purity chips wrap.

The supplied web runner is for the scaffold preview. To add native Android scaffolding with Flutter, run `flutter create --platforms=android .` inside `app`.

## Before the Supabase tables

Compare spot, IBJA and MCX coverage for each metal. Check the provider's
`/latest` response and plan entitlements, confirm the quoted units and purity
for each authority series, and show comparable quotes or mark them unavailable.
The app owner will choose the displayed series before the schema is designed.
The purity labels in this preview describe sample rates only.

Finish Steps 2–5 before wiring Home to live data so that history can begin
collecting. Make the scheduler interval configurable for Free testing and
Copper launch. The app owner will add the rotated key to Supabase secrets.
