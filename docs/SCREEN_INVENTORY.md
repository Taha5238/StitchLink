# Screen Inventory

Source: `design/`. Tick a screen only when it is implemented in Flutter, wired to the API and covered by a test.
Numbers match the labels inside the design collages.

## Design gaps and decisions

| # | Gap / conflict | Decision |
|---|---|---|
| G1 | No design files for **Tailor screens 1–10** (auth, onboarding) and **81–100** (support, settings, global states) | Build from the master prompt list, reusing Rider/Customer patterns for the same screen types |
| G2 | `design/tailor app/StitchLink Admin Panel UI Audit Dashboard.png` is an Admin image | Treated as Admin reference |
| G3 | Currency: customer screens 15–68 and 85–93 show ₹ (Bengaluru), the rest show PKR (Lahore, JazzCash, CNIC) | **PKR** default; currency is a platform setting |
| G4 | OTP length: customer/admin 6 digits, rider 4, delivery OTP 4 | Configurable per purpose |
| G5 | Admin batch 06 labels screen 42 as "22. Rider Listing & Search" but shows All Orders | Screen 42 = All Orders |
| G6 | Admin overview "Batch 01 – Core Flow" repeats later modules | Overview reference only, not extra screens |
| G7 | Customer alteration flow has two variants (Storyboard-1, Workflow-2) both numbered 59–68 | **Workflow Screens-2** (urgency + calendar, matches stitching flow) is primary |
| G8 | Commission: tailor screens show flat 10%, admin 106 shows 15% / tiers | Configurable: percentage, fixed or tiered; seed = percentage 10% |
| G9 | Fonts in collages are not named | Poppins per `design_tokens.json` |
| G10 | Admin login shows "Continue with Google" | Not built: needs OAuth client IDs and an admin account-linking rule |
| G11 | Admin live maps show street maps | No map provider/key chosen: positions and path are drawn on a plain grid |
| G12 | Language screens list several languages | Only English exists; no translations supplied |
| G13 | Admin 128 shows "Restore" | Restore is deliberately not exposed over HTTP (`scripts/restore_backup.py`) |
| G14 | Admin 129 shows 24 h resource graphs | The API reports current values only; no metrics store |
| G15 | Collages contain photographs (login mannequin, people) | No separate photo files used; brand panel and initials avatars instead |

## Customer App (150) — `design/Customer APP UI/`

### Onboarding & auth — *Tailoring App UI Showcase*
- [~] 01 Splash — plain brand gradient, no fabric photograph
- [~] 02 Onboarding 1 (Perfect Fit) — icon instead of photograph
- [~] 03 Onboarding 2 (Measurements) — icon instead of photograph
- [~] 04 Onboarding 3 (Preview / Try-On) — icon instead of photograph
- [~] 05 Onboarding 4 (Find Tailor) — icon instead of photograph
- [~] 06 Welcome (Sign in / Create / Google) — no Google button, no mannequin photograph
- [x] 07 Create Account
- [~] 08 Login — no Google button; no "Email / Mobile | Password" toggle
- [~] 09 OTP Verification — uses the system keypad
- [x] 10 Reset Password

### Setup, home, discovery — *Tailoring App UI Journey*
- [x] 11 Profile Setup
- [x] 12 Location Permission
- [x] 13 Add Address
- [x] 14 Address Saved (sheet)
- [~] 15 Home Dashboard — banner and category photographs replaced by icons; single banner, no carousel
- [x] 16 Global Search
- [x] 17 Search Results
- [x] 18 Filter Tailors (sheet)
- [x] 19 Tailor Profile (Overview/Portfolio/Reviews/Info)
- [x] 20 Book Service – Garment Type

### Measurements — *Digital Measurement Screens*
- [x] 21 Measurement Center
- [x] 22 Measurement Profiles
- [x] 23 Create Profile
- [~] 24 Manual Entry (Upper/Lower/Review) — no body illustration beside the fields
- [~] 25 Measurement Guide — text guide; no annotated body illustration
- [x] 26 Profile Details
- [x] 27 Edit Measurements
- [x] 28 History & Compare

### AI measurement — *AI Measurement App Flow*
- [~] 29 Intro — no model illustration
- [~] 30 Enter Height — no height illustration
- [x] 31 Camera Permission
- [~] 32 Front Capture — system camera with a tips list; no live camera frame
- [~] 33 Side Capture — system camera with a tips list; no live camera frame
- [x] 34 Photo Review
- [x] 35 Processing
- [~] 36 Results — success path tested with fake data only: pose model not downloaded
- [~] 37 Confirm & Save — success path tested with fake data only: pose model not downloaded
- [x] 38 Failure

### New stitching — *New Stitching Order Flow*, *Order Journey Screens*
- [~] 39 Intro — no mannequin artwork
- [x] 40 Garment Category
- [x] 41 Garment Type
- [x] 42 Fabric Details
- [x] 43 Design & Style
- [~] 44 Design Preview — reference photo and summary; no 360-degree preview
- [x] 45 Select Measurements
- [x] 46 Instructions & Reference Images
- [x] 47 Deadline & Urgency
- [x] 48 Select Tailor / Auto Assign
- [x] 49 Pickup Preference
- [x] 50 Pickup Address
- [x] 51 Pickup Date & Slot
- [x] 52 Order Review
- [x] 53 Price Breakdown
- [x] 54 Confirm Order (sheet)
- [x] 55 Order Placed
- [x] 56 Order Details (placed)
- [x] 57 Assignment Pending
- [x] 58 Tailor Assigned

### Alteration — *Alteration Workflow Screens-2*
- [~] 59 Intro — no mannequin artwork
- [x] 60 Select Garment
- [x] 61 Upload Photos
- [x] 62 Alteration Type
- [x] 63 Describe
- [x] 64 Pickup Preference
- [x] 65 Deadline
- [x] 66 Select Tailor
- [x] 67 Review
- [x] 68 Submitted

### AI Studio — *AI Fashion Studio Screens*
- [~] 69 Studio Home — no artwork
- [~] 70 Design Chat — text chat only; no image attachment
- [x] 71 Prompt Suggestions
- [~] 72 Recommendations — merged into design details (74); images only when the provider returns them
- [x] 73 Conversation History
- [~] 74 Generated Design Details — single image; no gallery thumbnails

### Virtual try-on — *Virtual Try-On UI Collage*
- [~] 75 Intro — no artwork
- [x] 76 Upload Photo
- [~] 77 Review & Crop — photo review only; no cropping
- [~] 78 Select Outfit — development catalogue has no outfits: tested with fake data; no hearts
- [~] 79 Garment Details — tested with fake data only; no rating
- [x] 80 Processing
- [x] 81 Result
- [~] 82 Before/After — side by side; no slider
- [~] 83 Saved Looks — saved / all filter instead of garment categories
- [x] 84 Error

### Orders — *My Orders & Order Management*
- [x] 85 My Orders
- [x] 86 Order Details
- [x] 87 Timeline
- [x] 88 Tailor Information
- [x] 89 Cancel Request
- [x] 90 Cancel Confirmation (sheet)
- [x] 91 Report Issue
- [~] 92 Receipt (PDF/share) — PDF download and share not run on a device
- [x] 93 Order Support
- [~] 94 Tracking — route sketch without street map (G11)

### Fitting & revision — *Fitting and Revision Storyboard*
- [x] 95 Fitting Request
- [x] 96 Appointment Details
- [x] 97 Reschedule (sheet)
- [x] 98 Fitting Feedback
- [x] 99 Fit Satisfaction
- [x] 100 Revision Request
- [x] 101 Revision Photos
- [x] 102 Revision Details
- [x] 103 Revision Tracking
- [x] 104 Revision Completed

### Addresses, pickup, delivery — *Pickup and Delivery Screens*
- [x] 105 Address Book
- [x] 106 Add Address
- [x] 107 Edit Address
- [x] 108 Pickup Scheduling
- [x] 109 Delivery Details
- [~] 110 Pickup Tracking — route sketch without street map (G11)
- [x] 111 Rider Information
- [~] 112 Delivery Tracking — route sketch without street map (G11)
- [x] 113 Delivery Confirmation
- [x] 114 Delivery Failed

### Notifications — *Notification Suite*
- [x] 115 Center
- [x] 116 Categories
- [x] 117 Details
- [x] 118 Preferences & Quiet Hours
- [~] 119 Push Permission — enables the preference; device push needs FCM
- [x] 120 Empty

### Account — *Customer Account Screens*
- [x] 121 Profile Dashboard
- [x] 122 Edit Profile
- [x] 123 Saved Designs
- [x] 124 Favorite Tailors
- [x] 125 Help & Support
- [x] 126 FAQ
- [x] 127 Contact Support
- [x] 128 Tickets
- [x] 129 Ticket Details
- [x] 130 Settings
- [~] 131 Privacy & Data — data export not run on a device
- [x] 132 Change Password
- [~] 133 Language — English only (G12)
- [x] 134 Theme
- [~] 135 Terms — plain text page; no section accordion
- [~] 136 Privacy Policy — plain text page; no section accordion
- [~] 137 About — no store rating link

### Global states — *Mobile UI States Collage*
- [x] 138 Logout (sheet)
- [x] 139 Exit App (sheet)
- [x] 140 Delete Account (sheet)
- [x] 141 Delete Measurement Profile (sheet)
- [x] 142 Discard Changes (sheet)
- [~] 143 Image Source (sheet) — camera / gallery sheet; system picker faked in tests; no file browser
- [x] 144 Report Issue (sheet)
- [x] 145 No Internet
- [x] 146 General Error
- [x] 147 Session Expired
- [x] 148 Search Empty
- [x] 149 Loading & Skeletons
- [x] 150 Toasts

## Tailor App (100) — `design/tailor app/`

### Auth (no design — G1)
- [ ] 01 Splash
- [ ] 02 Onboarding
- [ ] 03 Login
- [ ] 04 Registration
- [ ] 05 OTP
- [ ] 06 Forgot Password
- [ ] 07 Reset Password
- [ ] 08 Verification Pending
- [ ] 09 Verification Approved / Rejected (state of the planned auth group)
- [ ] 10 Session Expired

### Registration — *Tailor Registration Flow*
- [ ] 11 Profile Setup Intro
- [ ] 12 Personal Information
- [ ] 13 Workshop Information
- [ ] 14 Address & Location
- [ ] 15 Specializations
- [ ] 16 Services & Pricing
- [ ] 17 Working Hours
- [ ] 18 Portfolio Upload
- [ ] 19 Verification Documents
- [ ] 20 Registration Review

### Dashboard & orders — *Tailor Dashboard UI Showcase*
- [ ] 21 Home
- [ ] 22 New Requests
- [ ] 23 Request Details
- [ ] 24 Accept/Reject (sheet)
- [ ] 25 Active Orders
- [ ] 26 Order Details
- [ ] 27 Garment Images
- [ ] 28 Customer Measurements
- [ ] 29 Instructions & Notes
- [ ] 30 Accepted Confirmation

### Production — *Production Progress Screens*
- [ ] 31 Production Dashboard
- [ ] 32 Work Started
- [ ] 33 Progress Update
- [ ] 34 Stage Selection
- [ ] 35 WIP Photos (max 5)
- [ ] 36 Production Notes
- [ ] 37 Quality Checklist
- [ ] 38 Final Finishing
- [ ] 39 Ready for Pickup
- [ ] 40 Completed

### Measurements & chat — *Tailor App Screens 41–50*
- [ ] 41 Measurement Dashboard
- [ ] 42 Customer Measurement Profile
- [ ] 43 History & Versions
- [ ] 44 Add/Edit
- [ ] 45 Notes & Instructions
- [ ] 46 Chat List
- [ ] 47 Conversation
- [ ] 48 Send Attachments
- [ ] 49 Clarification Request
- [ ] 50 Communication History

### Workshop — *Workshop Management Showcase*
- [ ] 51 Workshop Dashboard
- [ ] 52 Workshop Profile
- [ ] 53 Edit Workshop
- [ ] 54 Working Hours
- [ ] 55 Availability Calendar
- [ ] 56 Acceptance Settings
- [ ] 57 Temporary Closure
- [ ] 58 Holidays & Leave
- [ ] 59 Capacity
- [ ] 60 Updated Confirmation

### Earnings — *Earnings & Payments UI Showcase*
- [ ] 61 Earnings Dashboard
- [ ] 62 Daily
- [ ] 63 Weekly
- [ ] 64 Monthly
- [ ] 65 Transactions
- [ ] 66 Order Payment Details
- [ ] 67 Commission & Deductions
- [ ] 68 Payout Dashboard
- [ ] 69 Payment Methods
- [ ] 70 Withdrawal

### Growth — *Tailor Business Growth Dashboard*
- [ ] 71 Ratings Dashboard
- [ ] 72 Reviews
- [ ] 73 Review Details
- [ ] 74 Feedback
- [ ] 75 Respond
- [ ] 76 Performance Analytics
- [ ] 77 Completion Statistics
- [ ] 78 Customer Retention
- [ ] 79 Portfolio
- [ ] 80 Growth Insights

### Support & settings (no design — G1)
- [ ] 81 Notifications
- [ ] 82 Notification Details
- [ ] 83 Help & Support
- [ ] 84 Create Ticket
- [ ] 85 My Tickets
- [ ] 86 FAQ
- [ ] 87 App Settings
- [ ] 88 Profile & Account
- [ ] 89 Security & Privacy
- [ ] 90 Logout & Account Actions

### Global states (no design — G1)
- [ ] 91 Logout Confirmation
- [ ] 92 Deactivate Account
- [ ] 93 Delete Account
- [ ] 94 Reject Order
- [ ] 95 Cancel Accepted Order
- [ ] 96 Pause New Requests
- [ ] 97 Network Error
- [ ] 98 No Orders
- [ ] 99 Loading & Skeletons
- [ ] 100 Error & Success Toasts

## Rider App (96) — `design/Rider App UI/`

### Onboarding & auth — *Screen Showcase*
- [ ] 01 Splash
- [ ] 02 Onboarding Earn
- [ ] 03 Onboarding Manage Orders
- [ ] 04 Onboarding Grow Income
- [ ] 05 Get Started
- [ ] 06 Sign Up
- [ ] 07 OTP (4 digit)
- [ ] 08 Login
- [ ] 09 Forgot Password
- [ ] 10 Reset Password

### Profile setup — *Profile Setup Screens*
- [ ] 11 Setup Intro
- [ ] 12 Profile Photo
- [ ] 13 Personal Information
- [ ] 14 Vehicle Type
- [ ] 15 Vehicle Details
- [ ] 16 Vehicle Registration
- [ ] 17 CNIC
- [ ] 18 Documents
- [ ] 19 Emergency Contact
- [ ] 20 Submitted

### Dashboard & pickup — *Dashboard Showcase*
- [ ] 21 Dashboard
- [ ] 22 Today's Tasks
- [ ] 23 New Pickup Requests
- [ ] 24 Request Details
- [ ] 25 Accept/Reject
- [ ] 26 Active Pickup
- [ ] 27 Navigation
- [ ] 28 Arrived
- [ ] 29 Scan QR
- [ ] 30 Pickup Successful

### Delivery — *Delivery Management*
- [ ] 31 Active Deliveries
- [ ] 32 Delivery Details
- [ ] 33 Pickup Verification
- [ ] 34 Navigation
- [ ] 35 Arrived
- [ ] 36 Contact Options
- [ ] 37 Scan Delivery QR
- [ ] 38 Customer OTP
- [ ] 39 Delivery Successful
- [ ] 40 Delivery Failed

### Earnings — *Earnings Dashboard Collection*
- [ ] 41 Dashboard
- [ ] 42 Today
- [ ] 43 Weekly
- [ ] 44 Monthly
- [ ] 45 Transactions
- [ ] 46 Payment Details
- [ ] 47 Withdraw
- [ ] 48 Bank Account
- [ ] 49 Performance & Ratings
- [ ] 50 Summary (PDF)

### Schedule & profile — *Schedule & Profile*
- [ ] 51 Availability Dashboard
- [ ] 52 Online/Offline
- [ ] 53 Weekly Schedule
- [ ] 54 Working Hours
- [ ] 55 Break Time
- [ ] 56 Profile
- [ ] 57 Edit Personal
- [ ] 58 Edit Vehicle
- [ ] 59 Profile Photo
- [ ] 60 Account Details

### Notifications & support — *Support Screens*
- [ ] 61 Notification Center
- [ ] 62 New Pickup Alert
- [ ] 63 New Delivery Alert
- [ ] 64 Task Reminder
- [ ] 65 Preferences
- [ ] 66 Help Dashboard
- [ ] 67 FAQ
- [ ] 68 Report Issue
- [ ] 69 Ticket Details
- [ ] 70 Contact Support

### Settings — *Settings App Screens*
- [ ] 71 Settings
- [ ] 72 Account & Privacy
- [ ] 73 Change Password
- [ ] 74 Two-Factor
- [ ] 75 Document Status
- [ ] 76 Language
- [ ] 77 Theme
- [ ] 78 Terms
- [ ] 79 Privacy Policy
- [ ] 80 Logout / Deactivate

### Sheets & states — *UI Storyboard*
- [ ] 81 Logout
- [ ] 82 Go Offline
- [ ] 83 Reject Request
- [ ] 84 Cancel Task
- [ ] 85 Contact Customer
- [ ] 86 Report Problem
- [ ] 87 Permissions
- [ ] 88 GPS Error
- [ ] 89 Network Error
- [ ] 90 No Tasks
- [ ] 91 No Earnings
- [ ] 92 No Notifications
- [ ] 93 Skeletons
- [ ] 94 Session Expired
- [ ] 95 General Error
- [ ] 96 Toasts

## Admin Dashboard (140) — `design/Admin App UI/`

`[x]` = built, wired to the API and opened against the live development backend at 1440 / 820 / 390 px.
Pixel comparison with the collages was done by eye on a few screens only (login, dashboard, order list),
so visual fidelity of the rest still needs owner review. `[~]` = partial, with the reason.

### Auth & access — *Authentication UI Showcase*
- [~] 001 Login — no "Continue with Google" button for admins (G10)
- [x] 002 Forgot Password
- [x] 003 OTP
- [x] 004 Reset Password
- [x] 005 2FA (authenticator / SMS)
- [x] 006 Profile Setup
- [x] 007 Profile Details
- [x] 008 Users & Roles
- [x] 009 Create Admin User
- [x] 010 Role Permissions

### Customers
- [x] 011 Dashboard
- [x] 012 Listing
- [x] 013 Profile
- [x] 014 Order History
- [x] 015 Measurements
- [x] 016 Activity
- [x] 017 Reviews
- [x] 018 Support Issues
- [x] 019 Edit
- [x] 020 Block/Suspend

### Tailors
- [x] 021 Dashboard
- [x] 022 Listing
- [x] 023 Profile
- [x] 024 Registration Requests
- [x] 025 Verification Documents
- [x] 026 Approve/Reject
- [x] 027 Services & Specializations
- [x] 028 Portfolio
- [x] 029 Performance
- [x] 030 Suspend/Deactivate

### Riders
- [x] 031 Dashboard
- [x] 032 Listing
- [x] 033 Profile
- [x] 034 Registration Requests
- [x] 035 CNIC & Vehicle Verification
- [x] 036 Approve/Reject
- [x] 037 Vehicle & Documents
- [x] 038 Performance & History
- [x] 039 Earnings & Payments
- [x] 040 Suspend/Deactivate

### Orders
- [x] 041 Dashboard
- [x] 042 All Orders
- [x] 043 Details
- [x] 044 Stitching Details
- [x] 045 Alteration Details
- [x] 046 Assign Tailor
- [x] 047 Status & Timeline
- [x] 048 Pricing & Payment
- [x] 049 Cancellation/Refund
- [x] 050 Issue & Dispute

### Assignment
- [x] 051 Dashboard
- [x] 052 Unassigned
- [x] 053 Assignment Details
- [x] 054 AI Recommendation
- [x] 055 Compare Tailors
- [x] 056 Manual Assignment
- [x] 057 Auto Configuration
- [x] 058 Rider Assignment
- [x] 059 History & Logs
- [x] 060 Reassign

### Operations
- [x] 061 Operations Dashboard
- [x] 062 Pickup Dashboard
- [x] 063 All Pickups
- [x] 064 Pickup Details
- [x] 065 Assign Rider
- [~] 066 Live Pickup Map — plotted positions, no map tiles (G11)
- [x] 067 Delivery Dashboard
- [x] 068 All Deliveries
- [~] 069 Live Delivery Map — plotted positions, no map tiles (G11)
- [x] 070 Failed Pickup/Delivery

### Deadlines & SLA
- [x] 071 Dashboard
- [x] 072 Approaching
- [x] 073 At Risk
- [x] 074 Order Deadline Details
- [x] 075 Workload & Capacity
- [x] 076 Production Progress
- [x] 077 Delayed
- [x] 078 Extension Approval
- [x] 079 Escalation
- [x] 080 Alert Configuration

### Reports
- [x] 081 Business Analytics
- [x] 082 Orders & Revenue
- [x] 083 Customer Analytics
- [x] 084 Tailor Performance
- [x] 085 Rider Performance
- [x] 086 Pickup & Delivery
- [x] 087 Financial
- [x] 088 Commission
- [x] 089 Custom Builder
- [~] 090 Export PDF/XLSX/CSV — server files tested; browser download not exercised

### AI monitoring
- [x] 091 Dashboard
- [x] 092 Recommendation Analytics
- [x] 093 Assignment Performance
- [x] 094 Risk Prediction
- [x] 095 Model Usage & Cost
- [x] 096 Request Logs
- [x] 097 Response Monitoring
- [x] 098 Failure Logs
- [x] 099 Configuration
- [x] 100 Alert Rules

### Settings
- [x] 101 Dashboard
- [x] 102 Business
- [x] 103 Service Categories
- [x] 104 Service Configuration
- [x] 105 Pricing & Fees
- [x] 106 Commission
- [x] 107 Tax & Payment
- [x] 108 Locations
- [x] 109 Hours & Holidays
- [x] 110 Maintenance & App Config

### Notifications
- [x] 111 Dashboard
- [x] 112 Customer Templates
- [x] 113 Tailor Templates
- [x] 114 Rider Templates
- [x] 115 Email Templates
- [x] 116 SMS Templates
- [x] 117 Push Campaign
- [x] 118 Broadcast
- [x] 119 Delivery Logs
- [x] 120 Provider Settings

### Security & system
- [x] 121 System Dashboard
- [x] 122 Audit Logs
- [x] 123 Login History
- [x] 124 Sessions & Devices
- [x] 125 Roles Overview
- [x] 126 API Keys & Integrations
- [x] 127 Webhooks
- [~] 128 Backup & Restore — restore is a server-side script by design, not run (G13)
- [~] 129 Health — no 24 h resource history chart (G14)
- [x] 130 Security Policies

### Profile & global
- [x] 131 My Profile
- [x] 132 Edit Profile
- [x] 133 Notification Preferences
- [~] 134 Language & Region — English only (G12)
- [~] 135 Appearance — dark theme not visually reviewed
- [x] 136 Help Center
- [x] 137 Support & Issue Reporting
- [x] 138 Global Search
- [x] 139 Activity Center
- [x] 140 Logout / Terminate Sessions
