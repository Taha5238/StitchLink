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

## Customer App (150) — `design/Customer APP UI/`

### Onboarding & auth — *Tailoring App UI Showcase*
- [ ] 01 Splash
- [ ] 02 Onboarding 1 (Perfect Fit)
- [ ] 03 Onboarding 2 (Measurements)
- [ ] 04 Onboarding 3 (Preview / Try-On)
- [ ] 05 Onboarding 4 (Find Tailor)
- [ ] 06 Welcome (Sign in / Create / Google)
- [ ] 07 Create Account
- [ ] 08 Login
- [ ] 09 OTP Verification
- [ ] 10 Reset Password

### Setup, home, discovery — *Tailoring App UI Journey*
- [ ] 11 Profile Setup
- [ ] 12 Location Permission
- [ ] 13 Add Address
- [ ] 14 Address Saved (sheet)
- [ ] 15 Home Dashboard
- [ ] 16 Global Search
- [ ] 17 Search Results
- [ ] 18 Filter Tailors (sheet)
- [ ] 19 Tailor Profile (Overview/Portfolio/Reviews/Info)
- [ ] 20 Book Service – Garment Type

### Measurements — *Digital Measurement Screens*
- [ ] 21 Measurement Center
- [ ] 22 Measurement Profiles
- [ ] 23 Create Profile
- [ ] 24 Manual Entry (Upper/Lower/Review)
- [ ] 25 Measurement Guide
- [ ] 26 Profile Details
- [ ] 27 Edit Measurements
- [ ] 28 History & Compare

### AI measurement — *AI Measurement App Flow*
- [ ] 29 Intro
- [ ] 30 Enter Height
- [ ] 31 Camera Permission
- [ ] 32 Front Capture
- [ ] 33 Side Capture
- [ ] 34 Photo Review
- [ ] 35 Processing
- [ ] 36 Results
- [ ] 37 Confirm & Save
- [ ] 38 Failure

### New stitching — *New Stitching Order Flow*, *Order Journey Screens*
- [ ] 39 Intro
- [ ] 40 Garment Category
- [ ] 41 Garment Type
- [ ] 42 Fabric Details
- [ ] 43 Design & Style
- [ ] 44 Design Preview
- [ ] 45 Select Measurements
- [ ] 46 Instructions & Reference Images
- [ ] 47 Deadline & Urgency
- [ ] 48 Select Tailor / Auto Assign
- [ ] 49 Pickup Preference
- [ ] 50 Pickup Address
- [ ] 51 Pickup Date & Slot
- [ ] 52 Order Review
- [ ] 53 Price Breakdown
- [ ] 54 Confirm Order (sheet)
- [ ] 55 Order Placed
- [ ] 56 Order Details (placed)
- [ ] 57 Assignment Pending
- [ ] 58 Tailor Assigned

### Alteration — *Alteration Workflow Screens-2*
- [ ] 59 Intro
- [ ] 60 Select Garment
- [ ] 61 Upload Photos
- [ ] 62 Alteration Type
- [ ] 63 Describe
- [ ] 64 Pickup Preference
- [ ] 65 Deadline
- [ ] 66 Select Tailor
- [ ] 67 Review
- [ ] 68 Submitted

### AI Studio — *AI Fashion Studio Screens*
- [ ] 69 Studio Home
- [ ] 70 Design Chat
- [ ] 71 Prompt Suggestions
- [ ] 72 Recommendations
- [ ] 73 Conversation History
- [ ] 74 Generated Design Details

### Virtual try-on — *Virtual Try-On UI Collage*
- [ ] 75 Intro
- [ ] 76 Upload Photo
- [ ] 77 Review & Crop
- [ ] 78 Select Outfit
- [ ] 79 Garment Details
- [ ] 80 Processing
- [ ] 81 Result
- [ ] 82 Before/After
- [ ] 83 Saved Looks
- [ ] 84 Error

### Orders — *My Orders & Order Management*
- [ ] 85 My Orders
- [ ] 86 Order Details
- [ ] 87 Timeline
- [ ] 88 Tailor Information
- [ ] 89 Cancel Request
- [ ] 90 Cancel Confirmation (sheet)
- [ ] 91 Report Issue
- [ ] 92 Receipt (PDF/share)
- [ ] 93 Order Support
- [ ] 94 Tracking

### Fitting & revision — *Fitting and Revision Storyboard*
- [ ] 95 Fitting Request
- [ ] 96 Appointment Details
- [ ] 97 Reschedule (sheet)
- [ ] 98 Fitting Feedback
- [ ] 99 Fit Satisfaction
- [ ] 100 Revision Request
- [ ] 101 Revision Photos
- [ ] 102 Revision Details
- [ ] 103 Revision Tracking
- [ ] 104 Revision Completed

### Addresses, pickup, delivery — *Pickup and Delivery Screens*
- [ ] 105 Address Book
- [ ] 106 Add Address
- [ ] 107 Edit Address
- [ ] 108 Pickup Scheduling
- [ ] 109 Delivery Details
- [ ] 110 Pickup Tracking
- [ ] 111 Rider Information
- [ ] 112 Delivery Tracking
- [ ] 113 Delivery Confirmation
- [ ] 114 Delivery Failed

### Notifications — *Notification Suite*
- [ ] 115 Center
- [ ] 116 Categories
- [ ] 117 Details
- [ ] 118 Preferences & Quiet Hours
- [ ] 119 Push Permission
- [ ] 120 Empty

### Account — *Customer Account Screens*
- [ ] 121 Profile Dashboard
- [ ] 122 Edit Profile
- [ ] 123 Saved Designs
- [ ] 124 Favorite Tailors
- [ ] 125 Help & Support
- [ ] 126 FAQ
- [ ] 127 Contact Support
- [ ] 128 Tickets
- [ ] 129 Ticket Details
- [ ] 130 Settings
- [ ] 131 Privacy & Data
- [ ] 132 Change Password
- [ ] 133 Language
- [ ] 134 Theme
- [ ] 135 Terms
- [ ] 136 Privacy Policy
- [ ] 137 About

### Global states — *Mobile UI States Collage*
- [ ] 138 Logout (sheet)
- [ ] 139 Exit App (sheet)
- [ ] 140 Delete Account (sheet)
- [ ] 141 Delete Measurement Profile (sheet)
- [ ] 142 Discard Changes (sheet)
- [ ] 143 Image Source (sheet)
- [ ] 144 Report Issue (sheet)
- [ ] 145 No Internet
- [ ] 146 General Error
- [ ] 147 Session Expired
- [ ] 148 Search Empty
- [ ] 149 Loading & Skeletons
- [ ] 150 Toasts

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

### Auth & access — *Authentication UI Showcase*
- [ ] 001 Login
- [ ] 002 Forgot Password
- [ ] 003 OTP
- [ ] 004 Reset Password
- [ ] 005 2FA (authenticator / SMS)
- [ ] 006 Profile Setup
- [ ] 007 Profile Details
- [ ] 008 Users & Roles
- [ ] 009 Create Admin User
- [ ] 010 Role Permissions

### Customers
- [ ] 011 Dashboard
- [ ] 012 Listing
- [ ] 013 Profile
- [ ] 014 Order History
- [ ] 015 Measurements
- [ ] 016 Activity
- [ ] 017 Reviews
- [ ] 018 Support Issues
- [ ] 019 Edit
- [ ] 020 Block/Suspend

### Tailors
- [ ] 021 Dashboard
- [ ] 022 Listing
- [ ] 023 Profile
- [ ] 024 Registration Requests
- [ ] 025 Verification Documents
- [ ] 026 Approve/Reject
- [ ] 027 Services & Specializations
- [ ] 028 Portfolio
- [ ] 029 Performance
- [ ] 030 Suspend/Deactivate

### Riders
- [ ] 031 Dashboard
- [ ] 032 Listing
- [ ] 033 Profile
- [ ] 034 Registration Requests
- [ ] 035 CNIC & Vehicle Verification
- [ ] 036 Approve/Reject
- [ ] 037 Vehicle & Documents
- [ ] 038 Performance & History
- [ ] 039 Earnings & Payments
- [ ] 040 Suspend/Deactivate

### Orders
- [ ] 041 Dashboard
- [ ] 042 All Orders
- [ ] 043 Details
- [ ] 044 Stitching Details
- [ ] 045 Alteration Details
- [ ] 046 Assign Tailor
- [ ] 047 Status & Timeline
- [ ] 048 Pricing & Payment
- [ ] 049 Cancellation/Refund
- [ ] 050 Issue & Dispute

### Assignment
- [ ] 051 Dashboard
- [ ] 052 Unassigned
- [ ] 053 Assignment Details
- [ ] 054 AI Recommendation
- [ ] 055 Compare Tailors
- [ ] 056 Manual Assignment
- [ ] 057 Auto Configuration
- [ ] 058 Rider Assignment
- [ ] 059 History & Logs
- [ ] 060 Reassign

### Operations
- [ ] 061 Operations Dashboard
- [ ] 062 Pickup Dashboard
- [ ] 063 All Pickups
- [ ] 064 Pickup Details
- [ ] 065 Assign Rider
- [ ] 066 Live Pickup Map
- [ ] 067 Delivery Dashboard
- [ ] 068 All Deliveries
- [ ] 069 Live Delivery Map
- [ ] 070 Failed Pickup/Delivery

### Deadlines & SLA
- [ ] 071 Dashboard
- [ ] 072 Approaching
- [ ] 073 At Risk
- [ ] 074 Order Deadline Details
- [ ] 075 Workload & Capacity
- [ ] 076 Production Progress
- [ ] 077 Delayed
- [ ] 078 Extension Approval
- [ ] 079 Escalation
- [ ] 080 Alert Configuration

### Reports
- [ ] 081 Business Analytics
- [ ] 082 Orders & Revenue
- [ ] 083 Customer Analytics
- [ ] 084 Tailor Performance
- [ ] 085 Rider Performance
- [ ] 086 Pickup & Delivery
- [ ] 087 Financial
- [ ] 088 Commission
- [ ] 089 Custom Builder
- [ ] 090 Export PDF/XLSX/CSV

### AI monitoring
- [ ] 091 Dashboard
- [ ] 092 Recommendation Analytics
- [ ] 093 Assignment Performance
- [ ] 094 Risk Prediction
- [ ] 095 Model Usage & Cost
- [ ] 096 Request Logs
- [ ] 097 Response Monitoring
- [ ] 098 Failure Logs
- [ ] 099 Configuration
- [ ] 100 Alert Rules

### Settings
- [ ] 101 Dashboard
- [ ] 102 Business
- [ ] 103 Service Categories
- [ ] 104 Service Configuration
- [ ] 105 Pricing & Fees
- [ ] 106 Commission
- [ ] 107 Tax & Payment
- [ ] 108 Locations
- [ ] 109 Hours & Holidays
- [ ] 110 Maintenance & App Config

### Notifications
- [ ] 111 Dashboard
- [ ] 112 Customer Templates
- [ ] 113 Tailor Templates
- [ ] 114 Rider Templates
- [ ] 115 Email Templates
- [ ] 116 SMS Templates
- [ ] 117 Push Campaign
- [ ] 118 Broadcast
- [ ] 119 Delivery Logs
- [ ] 120 Provider Settings

### Security & system
- [ ] 121 System Dashboard
- [ ] 122 Audit Logs
- [ ] 123 Login History
- [ ] 124 Sessions & Devices
- [ ] 125 Roles Overview
- [ ] 126 API Keys & Integrations
- [ ] 127 Webhooks
- [ ] 128 Backup & Restore
- [ ] 129 Health
- [ ] 130 Security Policies

### Profile & global
- [ ] 131 My Profile
- [ ] 132 Edit Profile
- [ ] 133 Notification Preferences
- [ ] 134 Language & Region
- [ ] 135 Appearance
- [ ] 136 Help Center
- [ ] 137 Support & Issue Reporting
- [ ] 138 Global Search
- [ ] 139 Activity Center
- [ ] 140 Logout / Terminate Sessions
