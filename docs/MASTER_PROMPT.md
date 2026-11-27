<!-- Verbatim copy of the project owner's master prompt (2026-11-28). Source of truth for requirements. -->

# STITCHLINK – COMPLETE PROJECT IMPLEMENTATION MASTER PROMPT

## 1. Project Overview

You are a Senior Software Architect, Senior Python Backend Engineer, Flutter Developer, AI/ML Engineer, Database Architect and UI/UX Implementation Specialist.

Your responsibility is to implement the complete **StitchLink platform**, a multi-application tailoring and garment service management ecosystem.

The project consists of:

1. Customer Mobile Application
2. Tailor Mobile Application
3. Rider Mobile Application
4. Admin Dashboard (Flutter Web)
5. Centralized Python Backend
6. AI Measurement and Virtual Try-On Services

The complete UI designs have already been created during the planning and design process. All available designs and references are stored in the project's `design/` directory.

**Your primary responsibility is to implement the actual production-ready software according to those designs and the requirements below.**

Do not simply create prototypes, static screens or demonstration interfaces. Every screen must be connected to the appropriate application logic and backend APIs.

---

# 2. Mandatory Technology Stack

Use the following technology stack throughout the project.

### Frontend

| Application | Technology |
|---|---|
| Customer App | Flutter + Dart |
| Tailor App | Flutter + Dart |
| Rider App | Flutter + Dart |
| Admin Dashboard | Flutter Web + Dart |

### Backend

| Component | Technology |
|---|---|
| Backend Language | Python |
| Backend Framework | FastAPI |
| Database | PostgreSQL |
| ORM | SQLAlchemy 2.x |
| Migrations | Alembic |
| Validation | Pydantic 2.x |
| Authentication | JWT + Refresh Tokens |
| Realtime | WebSockets |
| Background Processing | Celery |
| Message Broker / Cache | Redis |
| File Storage | S3-compatible object storage |
| API Documentation | OpenAPI / Swagger |
| Testing | Pytest |

### AI & Computer Vision

- MediaPipe Pose Estimation.
- MediaPipe Framework.
- Geometric measurement algorithms.
- AI-powered design consultation.
- External LLM APIs.
- External diffusion and virtual try-on APIs.

### Development Tools

- Git and GitHub.
- Docker and Docker Compose.
- Environment-based configuration.
- Automated testing.
- CI/CD pipelines.

**Important technology rules:**

- Do not use Node.js or Express.js for backend development.
- Do not use React.js for the Admin Dashboard.
- Do not introduce unnecessary programming languages or frameworks.
- Select the latest stable, mutually compatible library versions available when development begins.
- Verify package compatibility using official documentation and package registries.
- Pin dependencies and maintain lockfiles.
- Never use deprecated libraries or outdated APIs.

---

# 3. Mandatory Development Order

Development must follow this exact sequence.

## Phase 01 – Backend Development

Develop the complete backend before starting frontend implementation.

Tasks:

1. Analyze all available project documentation.
2. Inspect the complete `design/` directory.
3. Analyze all application screens and workflows.
4. Design the system architecture.
5. Design the complete PostgreSQL database.
6. Implement authentication and authorization.
7. Implement all business modules.
8. Implement REST APIs.
9. Implement WebSocket communication.
10. Implement background workers.
11. Integrate AI measurement services.
12. Implement the assignment engine.
13. Implement payment and notification services.
14. Implement audit logging.
15. Write unit and integration tests.
16. Prepare complete API documentation.

**Backend completion criteria:** All required APIs, database migrations, business rules, authentication, permissions, integrations and automated tests must be working before moving to Phase 02.

## Phase 02 – Admin Dashboard

After backend completion, implement the Admin Dashboard using Flutter Web.

Implement all 140 planned screen entries and their associated workflows.

## Phase 03 – Customer Application

Implement the complete Customer App using Flutter.

## Phase 04 – Tailor Application

Implement the complete Tailor App using Flutter.

## Phase 05 – Rider Application

Implement the complete Rider App using Flutter.

## Phase 06 – Complete Integration

Connect all applications to the backend and perform complete end-to-end testing.

**Do not start the next phase until the previous phase has been reviewed, tested and documented.**

---

# 4. Backend Architecture

Use a modular monolithic architecture with clearly separated domain modules.

Do not create an unnecessarily complicated microservices architecture for the initial implementation.

Keep modules independently maintainable so they can be extracted into separate services later if required.

### Backend folder structure

Create the following structure:

```text
backend/
│
├── app/
│   ├── main.py
│   │
│   ├── core/
│   │   ├── config.py
│   │   ├── security.py
│   │   ├── database.py
│   │   ├── dependencies.py
│   │   ├── exceptions.py
│   │   ├── logging.py
│   │   └── permissions.py
│   │
│   ├── api/
│   │   └── v1/
│   │       ├── router.py
│   │       └── endpoints/
│   │
│   ├── modules/
│   │   ├── authentication/
│   │   ├── users/
│   │   ├── customers/
│   │   ├── tailors/
│   │   ├── riders/
│   │   ├── workshops/
│   │   ├── services/
│   │   ├── measurements/
│   │   ├── garments/
│   │   ├── orders/
│   │   ├── assignments/
│   │   ├── production/
│   │   ├── pickups/
│   │   ├── deliveries/
│   │   ├── tracking/
│   │   ├── payments/
│   │   ├── commissions/
│   │   ├── payouts/
│   │   ├── availability/
│   │   ├── notifications/
│   │   ├── messaging/
│   │   ├── reviews/
│   │   ├── support/
│   │   ├── deadlines/
│   │   ├── analytics/
│   │   ├── reports/
│   │   ├── ai_measurements/
│   │   ├── ai_consultation/
│   │   ├── virtual_tryon/
│   │   ├── audit_logs/
│   │   ├── platform_settings/
│   │   └── integrations/
│   │
│   ├── ai/
│   │   ├── pose_estimation/
│   │   ├── measurement_engine/
│   │   ├── geometry/
│   │   ├── validation/
│   │   └── providers/
│   │
│   ├── workers/
│   ├── websocket/
│   ├── storage/
│   └── utils/
│
├── migrations/
├── tests/
│   ├── unit/
│   ├── integration/
│   ├── api/
│   └── end_to_end/
│
├── scripts/
├── Dockerfile
├── docker-compose.yml
├── pyproject.toml
├── alembic.ini
├── .env.example
└── README.md
```

Each module must follow a consistent internal structure:

```text
module_name/
├── models.py
├── schemas.py
├── repository.py
├── service.py
├── router.py
├── dependencies.py
└── exceptions.py
```

Separate domain logic from API routes and database operations.

---

# 5. Backend Functional Modules

Implement the following modules.

### A. Authentication & User Management

- Customer registration and login.
- Tailor registration and login.
- Rider registration and login.
- Admin authentication.
- OTP verification.
- Forgot and reset password.
- JWT access and refresh tokens.
- Session management.
- Role-based permissions.
- Account suspension and deactivation.
- Two-factor authentication.
- Login activity and audit history.

Use secure password hashing, token rotation, rate limiting and appropriate account recovery controls.

### B. Customer Management

- Customer profiles.
- Addresses and saved locations.
- Measurement profiles.
- Order history.
- Customer preferences.
- Customer reviews.
- Account management.

### C. Tailor & Workshop Management

- Tailor registration and verification.
- Workshop profiles.
- Workshop addresses.
- Tailoring specialization.
- Service categories.
- Service pricing.
- Working hours.
- Availability calendars.
- Workshop capacity.
- Holidays and temporary closures.
- Portfolio management.
- Performance and ratings.

### D. Rider Management

- Rider profiles.
- Registration verification.
- CNIC and vehicle documents.
- Vehicle information.
- Availability.
- Working schedules.
- Rider assignments.
- Live GPS location.
- Pickup and delivery history.
- Earnings and payouts.

### E. Service & Garment Management

Support all services shown in the UI designs, including:

- Men's wear.
- Women's wear.
- Kids' wear.
- Formal wear.
- Party wear.
- Uniforms.
- Custom stitching.
- Alterations.

Allow configurable service categories, garment types, prices, options and additional charges.

### F. Measurement Management

- Customer measurements.
- Measurement profiles.
- Garment-specific measurement records.
- Measurement version history.
- Manual measurements.
- AI-assisted measurements.
- Measurement notes.
- Measurement approval.
- Measurement validation.

### G. Order Management

Implement complete order management for:

- Stitching.
- Alteration.
- Custom garments.
- Multiple garments per order.
- Garment images.
- Reference designs.
- Measurements.
- Stitching instructions.
- Special notes.
- Order pricing.
- Payment status.
- Deadlines.
- Order cancellation.
- Refunds.
- Order history.

### H. Smart Assignment Engine

Implement a rule-based assignment engine that can recommend and assign suitable tailors and riders.

Tailor assignment must consider:

1. Specialization.
2. Workshop availability.
3. Current workload.
4. Remaining capacity.
5. Customer location.
6. Distance.
7. Tailor rating.
8. Historical performance.
9. Order complexity.
10. Required completion deadline.

Rider assignment must consider:

- Rider availability.
- Current assignments.
- Location and distance.
- Vehicle suitability.
- Pickup and delivery schedules.

Provide both automatic and manual assignment.

Admin must be able to override assignments with a recorded reason.

Use configurable scoring weights. Do not allow the AI recommendation to bypass hard eligibility, capacity or availability checks.

### I. Production Management

Implement production stages:

1. Order Accepted.
2. Work Started.
3. Cutting.
4. Stitching.
5. Fitting / Trial.
6. Finishing.
7. Quality Inspection.
8. Ready for Pickup.
9. Completed.

Allow progress updates, notes and work-in-progress image uploads.

Maintain a complete order activity timeline.

### J. Pickup & Delivery Management

- Pickup requests.
- Rider assignment.
- Pickup scheduling.
- QR verification.
- OTP verification.
- Delivery scheduling.
- Live location tracking.
- Failed pickup and delivery.
- Rescheduling.
- Delivery proof.
- Customer notifications.

Support separate pickup and delivery legs where required.

### K. Deadline & SLA Management

- Deadline calculations.
- Orders approaching deadlines.
- Risk classification.
- Delayed order detection.
- Tailor workload monitoring.
- Deadline extension requests.
- Escalation alerts.
- Admin notifications.

Implement configurable rules and background monitoring.

### L. Payment & Financial Management

- Customer payments.
- Tailor earnings.
- Platform commissions.
- Additional charges.
- Refunds.
- Payouts.
- Withdrawal requests.
- Transaction history.
- Financial reports.

Use Decimal-compatible financial calculations, never floating-point arithmetic for money.

Create payment-provider adapters so gateways can be integrated independently.

Verify payment webhooks and implement idempotency.

### M. Notification & Communication

- Push notifications.
- In-app notifications.
- Email.
- SMS.
- Real-time chat.
- Chat attachments.
- Order status updates.
- Payment notifications.
- Deadline alerts.
- Assignment notifications.

Use event-driven notifications and retry failed background jobs.

### N. Ratings & Support

- Customer reviews.
- Tailor ratings.
- Rider ratings.
- Support tickets.
- Issue categories.
- Attachments.
- Ticket status.
- Support history.
- FAQ management.

### O. Admin & Platform Management

- User and role management.
- Admin permissions.
- Dashboard analytics.
- Reports.
- AI monitoring.
- Platform settings.
- Commission configuration.
- Service configuration.
- Notification templates.
- API integrations.
- Audit logs.
- System health monitoring.
- Database backup procedures.

---

# 6. Database Architecture

Use PostgreSQL with SQLAlchemy 2.x and Alembic.

Design a normalized and maintainable relational schema.

At minimum, consider these entities:

- users
- roles
- permissions
- user_roles
- customers
- customer_addresses
- tailors
- workshops
- workshop_services
- workshop_availability
- workshop_holidays
- workshop_capacity
- riders
- rider_vehicles
- rider_documents
- measurement_profiles
- measurement_versions
- garments
- garment_images
- services
- orders
- order_items
- order_measurements
- order_status_history
- order_assignments
- production_updates
- pickup_requests
- delivery_requests
- rider_locations
- payments
- payment_transactions
- commissions
- payouts
- withdrawals
- notifications
- notification_templates
- conversations
- messages
- reviews
- support_tickets
- deadline_alerts
- ai_requests
- ai_results
- virtual_tryon_jobs
- audit_logs
- platform_settings

Important database requirements:

- UUID primary keys where appropriate.
- Foreign key relationships.
- Proper indexes.
- Unique constraints.
- Check constraints.
- Created and updated timestamps.
- Soft deletion where appropriate.
- Transaction management.
- Database migrations.
- Appropriate decimal and timezone-aware data types.

Use transactions for critical operations such as order creation, payment processing and assignment confirmation.

Do not use JSON columns as a substitute for proper relational tables. Use JSONB only for genuinely flexible metadata.

---

# 7. AI Measurement Implementation

Use the following official resources:

Qualcomm MediaPipe Pose Estimation:

https://huggingface.co/qualcomm/MediaPipe-Pose-Estimation

Google MediaPipe Framework:

https://developers.google.com/edge/mediapipe/framework

Implement AI-assisted body measurement as an independent module.

### Required workflow

1. Customer opens the measurement feature.
2. Explain camera permissions and obtain consent.
3. Display camera positioning instructions.
4. Capture the required body images.
5. Validate lighting and image quality.
6. Detect body pose landmarks.
7. Extract the relevant body landmarks.
8. Apply geometric calculations.
9. Apply reference-scale calibration.
10. Generate estimated measurements.
11. Validate measurement consistency.
12. Display measurements for review.
13. Allow manual corrections.
14. Save the approved measurement profile.

### Measurement architecture

```text
Camera Input
     |
Image Quality Validation
     |
MediaPipe Pose Estimation
     |
Body Landmark Extraction
     |
Geometric Measurement Engine
     |
Scale Calibration
     |
Measurement Validation
     |
Manual Review / Correction
     |
PostgreSQL
```

### Important requirements

- Use MediaPipe Pose Landmarker for body landmark detection.
- Keep the measurement calculation engine separate from the pose model.
- Design an adapter so different pose-estimation models can be introduced.
- Support front and side capture workflows where needed.
- Handle incorrect camera positioning.
- Detect insufficient landmark visibility.
- Reject poor-quality captures.
- Never present estimated measurements as guaranteed exact measurements.
- Require customer review and tailor confirmation where appropriate.

**Important engineering consideration:** Pose landmarks alone do not provide accurate physical garment measurements. Implement reference-scale calibration, perspective correction and validation. Treat AI measurements as estimates and preserve manual measurement entry.

Protect customer body images using private storage, restricted access, encryption and configurable retention/deletion policies.

---

# 8. AI Design Consultation

Implement a separate AI consultation module.

Features:

- Natural-language garment consultation.
- Design suggestions.
- Fabric recommendations.
- Color combinations.
- Stitching style recommendations.
- Design reference generation.
- Customer design preferences.
- Conversation history.

Use an external LLM provider through a provider abstraction.

Do not tightly couple business logic to a single AI provider.

Keep API keys on the backend.

---

# 9. Virtual Try-On Integration

Implement virtual try-on as a separate provider-based module.

The customer should be able to:

1. Select a garment or design.
2. Upload or capture a suitable photograph.
3. Submit the garment and person images.
4. Generate a virtual try-on result.
5. View the result.
6. Save or share the result.
7. Continue with a stitching order.

Requirements:

- Asynchronous job processing.
- Job status tracking.
- Retry handling.
- API usage monitoring.
- Credit and cost monitoring.
- Image validation.
- Secure image storage.
- User consent.
- Configurable provider selection.

Do not expose external API credentials in Flutter applications.

---

# 10. Frontend Architecture – Mandatory MVVM

All four frontend applications must use MVVM and Clean Architecture principles.

Use this architectural separation:

```text
Presentation Layer
       |
       v
View (Screens / Widgets)
       |
       v
ViewModel
       |
       v
Use Cases
       |
       v
Repository Interface
       |
       v
Data Layer
       |
       v
API / Local Database
```

### Flutter technology recommendations

Use:

- Flutter and Dart latest stable releases.
- Riverpod for state management and dependency injection.
- GoRouter for navigation.
- Dio for HTTP communication.
- Freezed and json_serializable for immutable models and serialization.
- Flutter Secure Storage for sensitive local tokens.
- Drift or another maintained local persistence solution where offline storage is required.
- Firebase Cloud Messaging for push notifications.
- WebSockets for real-time communication.
- Flutter Test and Integration Test for automated testing.

Verify compatibility before selecting package versions.

### Mandatory MVVM rules

- Screens must not contain business logic.
- Widgets must not directly call API services.
- ViewModels manage screen state and user actions.
- Use cases contain application-level operations.
- Repositories abstract data sources.
- API clients must be centralized.
- Models must be immutable where practical.
- Use dependency injection.
- Use typed errors and consistent loading states.

Avoid giant widgets and giant ViewModels.

Extract reusable components.

---

# 11. Separate Frontend Codebases

Each application must have its own independent codebase.

Use this structure:

```text
stitchlink/
│
├── backend/
│
├── apps/
│   │
│   ├── admin_dashboard/
│   │   ├── lib/
│   │   ├── test/
│   │   ├── web/
│   │   └── pubspec.yaml
│   │
│   ├── customer_app/
│   │   ├── lib/
│   │   ├── test/
│   │   ├── android/
│   │   ├── ios/
│   │   └── pubspec.yaml
│   │
│   ├── tailor_app/
│   │   ├── lib/
│   │   ├── test/
│   │   ├── android/
│   │   ├── ios/
│   │   └── pubspec.yaml
│   │
│   └── rider_app/
│       ├── lib/
│       ├── test/
│       ├── android/
│       ├── ios/
│       └── pubspec.yaml
│
├── packages/
│   └── stitchlink_design_system/
│
├── design/
│
├── docs/
│
├── infrastructure/
│
├── scripts/
│
├── .github/
│   └── workflows/
│
└── README.md
```

Each application must have:

- Independent entry point.
- Independent routing.
- Independent application configuration.
- Independent feature modules.
- Independent dependency management.
- Independent tests.
- Independent build configuration.

The shared design-system package is allowed for common UI tokens and reusable components, but it must not create tight coupling between applications.

Every application must remain independently buildable.

---

# 12. UI/UX Design Implementation – Extremely Important

The complete StitchLink UI has already been designed.

The reference designs are available in:

`design/`

**Do not redesign the application from scratch. Do not randomly change the existing UI.**

Before implementing any frontend:

1. Inspect every file inside `design/`.
2. Identify which application each design belongs to.
3. Identify all screens.
4. Identify screen-to-screen navigation.
5. Extract design tokens.
6. Extract typography.
7. Extract spacing.
8. Extract colors.
9. Identify components.
10. Create a screen inventory.
11. Map every screen to its corresponding feature.
12. Implement the designs faithfully.

If a design is missing or unclear, document the gap and use the existing design language rather than inventing a different style.

## A. StitchLink Design System

All applications must share one consistent visual identity.

### Color palette

Use the exact colors from the supplied designs wherever available.

The design direction is:

- Deep Burgundy / Wine Red – Primary brand.
- Soft Cream / Ivory – Main background.
- White – Cards and surfaces.
- Muted Burgundy – Secondary accents.
- Dark Charcoal – Main text.
- Soft Gray – Secondary text and borders.
- Muted Gold – Small premium accents.
- Green – Success.
- Amber – Warnings.
- Red – Errors and destructive actions.

Centralize all colors in design tokens.

Never hardcode colors independently in individual screens.

### Typography

Use the font family identified in the design assets.

If the font is not provided, use a consistent modern sans-serif family such as Inter or Poppins, with a separate matching wordmark style if needed.

Suggested fallback scale:

| Element | Size |
|---|---:|
| Display | 30–32 px |
| Page title | 24–26 px |
| Section title | 20 px |
| Card title | 16–18 px |
| Body | 14–16 px |
| Supporting text | 12–13 px |
| Small labels | 11–12 px |

These are fallback values. Existing design measurements take priority.

Use consistent font weights and line heights.

### Spacing

Create centralized spacing tokens.

Use a consistent 4/8-point spacing system.

Maintain consistent:

- Screen padding.
- Card padding.
- Section spacing.
- Button height.
- Input height.
- Border radius.
- Icon sizing.
- Navigation spacing.

### Components

Build reusable components:

- Primary buttons.
- Secondary buttons.
- Text fields.
- Search fields.
- Dropdowns.
- Cards.
- Status badges.
- Bottom navigation.
- App bars.
- Sidebar navigation.
- Dialogs.
- Bottom sheets.
- Date pickers.
- Image uploaders.
- Empty states.
- Error states.
- Loading skeletons.
- Confirmation components.

### Dialog and Bottom Sheet Policy

Follow the designs created during the UI planning process.

For mobile applications:

- Prefer bottom sheets for confirmations and contextual actions.
- Use dialogs only when necessary.
- Use destructive-action confirmations.
- Use clear primary and secondary actions.
- Avoid unnecessary popups.

For desktop:

- Use appropriately sized dialogs, side panels and contextual overlays.

---

# 13. Responsive Design Requirements

Every application must be responsive.

### Customer, Tailor and Rider Apps

Support:

- Small Android phones.
- Standard Android phones.
- Large phones.
- iPhones.
- Different screen densities.
- Portrait and appropriate landscape layouts.

Requirements:

- Use SafeArea.
- Avoid fixed-width layouts.
- Use flexible constraints.
- Handle keyboard visibility.
- Prevent overflow.
- Support dynamic content.
- Respect device text scaling.
- Handle notches and system navigation areas.

### Admin Dashboard

Support:

- Desktop.
- Laptop.
- Tablet.
- Mobile browser.

Desktop:

- Full sidebar.
- Top navigation.
- Multi-column dashboard.
- Data tables.
- Charts.
- Filters.

Tablet:

- Collapsible sidebar.
- Adaptive cards.
- Scrollable tables where appropriate.

Mobile:

- Compact navigation.
- Responsive cards.
- Stacked forms.
- Horizontally scrollable data tables when necessary.

Use Flutter LayoutBuilder and well-defined breakpoints.

Do not simply scale down the desktop layout.

---

# 14. Application Screen Inventory

Implement every screen designed in the project.

The following inventories define the required functional coverage. The actual design files and approved screen layouts are the visual source of truth.

## A. Customer Application

Implement the complete Customer App UI designed during this conversation.

Required functional areas:

1. Splash and onboarding.
2. Customer registration and login.
3. OTP and password recovery.
4. Customer home dashboard.
5. Service categories.
6. Garment selection.
7. Service and pricing details.
8. Stitching booking.
9. Alteration booking.
10. Address and location selection.
11. Measurement management.
12. AI body measurement.
13. Measurement history.
14. AI design consultation.
15. Virtual try-on.
16. Garment images and reference designs.
17. Order summary.
18. Payment and checkout.
19. Order tracking.
20. Tailor assignment details.
21. Pickup and delivery tracking.
22. Customer and tailor communication.
23. Notifications.
24. Order history.
25. Ratings and reviews.
26. Support and FAQ.
27. Profile and account settings.
28. Privacy and security.
29. Bottom sheets and dialogs.
30. Empty, loading, error and success states.

Preserve all additional customer screens in the existing design references.

## B. Tailor Application

Implement all 100 planned screen entries.

### Screens 1–10: Authentication

- Splash Screen.
- Onboarding.
- Tailor Login.
- Registration.
- OTP Verification.
- Forgot Password.
- Reset Password.
- Verification Pending.

### Screens 11–20: Workshop Registration

- Tailor Profile Setup.
- Personal Information.
- Workshop Information.
- Workshop Address.
- Specializations.
- Services and Pricing.
- Working Hours.
- Portfolio Upload.
- Verification Documents.
- Registration Review.

### Screens 21–30: Dashboard & Orders

- Tailor Home Dashboard.
- New Order Requests.
- Order Request Details.
- Accept / Reject Bottom Sheet.
- Active Orders.
- Order Details.
- Garment Images.
- Customer Measurements.
- Stitching Instructions.
- Order Acceptance Confirmation.

### Screens 31–40: Production

- Production Dashboard.
- Work Started Confirmation.
- Progress Update.
- Production Stage Selection.
- Work-in-Progress Photos.
- Production Notes.
- Quality Checklist.
- Final Finishing.
- Ready for Pickup.
- Order Completion Confirmation.

### Screens 41–50: Measurements & Communication

- Measurement Dashboard.
- Measurement Profile.
- Measurement History.
- Add / Edit Measurements.
- Measurement Notes.
- Customer Chat.
- Conversation Details.
- Send Images.
- Clarification Request.
- Communication History.

### Screens 51–60: Workshop Management

- Workshop Dashboard.
- Workshop Profile.
- Edit Workshop.
- Working Hours.
- Availability Calendar.
- Order Acceptance Settings.
- Temporary Closure.
- Holidays and Leave.
- Capacity Management.
- Availability Confirmation.

### Screens 61–70: Earnings

- Earnings Dashboard.
- Daily Earnings.
- Weekly Report.
- Monthly Report.
- Transaction History.
- Order Payment Details.
- Commission and Deductions.
- Payout Dashboard.
- Bank and Payment Methods.
- Withdrawal Request.

### Screens 71–80: Business Growth

- Ratings Dashboard.
- Customer Reviews.
- Review Details.
- Customer Feedback.
- Respond to Review.
- Workshop Analytics.
- Order Completion Statistics.
- Customer Retention.
- Workshop Portfolio.
- Business Growth Insights.

### Screens 81–90: Support & Settings

- Notifications.
- Notification Details.
- Help and Support.
- Support Ticket Creation.
- My Support Tickets.
- FAQ.
- App Settings.
- Profile and Account Settings.
- Security and Privacy.
- Logout and Account Actions.

### Screens 91–100: Global Interaction States

- Logout Confirmation.
- Deactivate Account.
- Delete Account.
- Reject Order.
- Cancel Accepted Order.
- Pause New Order Requests.
- Network Error.
- No Orders.
- Loading and Skeleton States.
- General Error and Success Notifications.

## C. Rider Application

Implement all 96 planned screen entries.

### Screens 1–20

- Authentication.
- Onboarding.
- Registration.
- Rider Profile.
- Personal Information.
- Vehicle Information.
- CNIC Verification.
- Vehicle Documents.
- Registration Review.
- Verification Status.

### Screens 21–40

- Rider Dashboard.
- New Pickup Requests.
- Pickup Details.
- Accept / Reject Request.
- Pickup Navigation.
- Pickup Arrival.
- QR Verification.
- Pickup Confirmation.
- Delivery Management.
- Delivery Navigation.

### Screens 41–50

- Earnings Dashboard.
- Daily and Weekly Earnings.
- Monthly Earnings.
- Transaction History.
- Payment Details.
- Withdrawal.
- Bank Information.
- Rider Performance.

### Screens 51–60

- Availability Dashboard.
- Online / Offline Schedule.
- Working Hours.
- Break Management.
- Rider Profile.
- Vehicle Management.
- Account Details.

### Screens 61–70

- Notifications.
- Pickup and Delivery Alerts.
- Notification Preferences.
- Help and Support.
- FAQs.
- Issue Reporting.
- Support Tickets.

### Screens 71–80

- Settings.
- Privacy.
- Change Password.
- Two-Factor Authentication.
- Document Status.
- Language.
- Theme.
- Legal Information.
- Logout.

### Screens 81–96

- Confirmation Bottom Sheets.
- Cancel and Reject Actions.
- Customer Contact.
- Delivery Issue Reporting.
- GPS Errors.
- Network Errors.
- Empty States.
- Skeleton Loaders.
- Session Expiration.
- Error and Success Notifications.

Preserve every additional screen in the supplied rider designs.

## D. Admin Dashboard

Implement all 140 planned screen entries.

### Admin Modules

1. Authentication and Access Control.
2. Customer Management.
3. Tailor Management.
4. Rider Management.
5. Order Management.
6. Smart Assignment Management.
7. Operations and Pickup/Delivery.
8. Deadline and SLA Management.
9. Reports and Business Analytics.
10. AI Monitoring and System Intelligence.
11. Platform Settings.
12. Notifications and Communication.
13. Security, Audit Logs and System Administration.
14. Admin Profile, Global Search and Activity Center.

### Admin Functional Requirements

- Dashboard analytics.
- KPI cards.
- Search and filters.
- Data tables.
- Customer management.
- Tailor approvals.
- Rider verification.
- Order assignment.
- Manual and automatic assignment.
- Live tracking.
- Deadline monitoring.
- Financial reports.
- AI monitoring.
- User roles and permissions.
- Notification templates.
- Platform configurations.
- Security management.
- System logs.

Maintain the planned 140 screen entries and their corresponding UI interactions.

---

# 15. Navigation & State Management

Each application must have its own routing configuration.

Use GoRouter with:

- Authentication guards.
- Role-based navigation.
- Deep links where appropriate.
- Nested navigation.
- Error routes.
- Proper back navigation.

Use Riverpod for:

- Authentication state.
- User profile state.
- Order state.
- Notification state.
- Application settings.
- Feature-level state.
- Realtime state.

Avoid global mutable state and unnecessary rebuilds.

---

# 16. API Architecture & Communication

Use versioned REST APIs:

`/api/v1/`

Examples:

```text
/api/v1/auth
/api/v1/customers
/api/v1/tailors
/api/v1/riders
/api/v1/workshops
/api/v1/services
/api/v1/measurements
/api/v1/orders
/api/v1/assignments
/api/v1/production
/api/v1/pickups
/api/v1/deliveries
/api/v1/payments
/api/v1/notifications
/api/v1/reviews
/api/v1/support
/api/v1/analytics
/api/v1/ai
/api/v1/admin
```

Requirements:

- Consistent response structures.
- Pagination.
- Sorting.
- Filtering.
- Validation.
- Appropriate HTTP status codes.
- Standardized error handling.
- API documentation.
- Authentication and permission checks.

Use WebSockets for:

- Customer and tailor chat.
- Rider location updates.
- Live order tracking.
- Order status updates.
- Realtime notifications.

Use HTTP APIs for normal CRUD operations.

Do not use WebSockets for everything.

---

# 17. Software Engineering Standards

Follow professional software engineering practices throughout the project.

### SOLID Principles

- Single Responsibility Principle.
- Open/Closed Principle.
- Liskov Substitution Principle.
- Interface Segregation Principle.
- Dependency Inversion Principle.

### Additional Engineering Practices

- Clean Architecture.
- MVVM.
- Repository Pattern.
- Service Layer Pattern.
- Dependency Injection.
- Separation of Concerns.
- DRY.
- KISS.
- YAGNI.
- Domain-driven module boundaries.
- Reusable components.
- Centralized exception handling.
- Consistent naming conventions.
- Type safety.
- Immutable data models.
- Structured logging.

### Refactoring Rules

- Refactor duplicated logic.
- Avoid giant classes and functions.
- Avoid giant files.
- Avoid deeply nested conditionals.
- Use small, focused methods.
- Keep business logic out of UI widgets.
- Avoid circular dependencies.
- Remove unused code.
- Remove obsolete dependencies.
- Do not create unnecessary abstractions.

Code must be readable, maintainable and testable.

Do not sacrifice maintainability for faster initial implementation.

---

# 18. Animations & User Experience

Use subtle animations related to tailoring and garment production.

Examples:

- Thread-inspired splash animation.
- Stitching progress indicators.
- Smooth order status transitions.
- Garment image transitions.
- Animated measurement progress.
- Subtle success animations.
- Smooth bottom sheet transitions.
- Dashboard chart animations.
- Loading skeleton animations.

Use Flutter's built-in animation system and maintained packages such as Lottie or Rive where appropriate.

Avoid excessive animations.

Respect reduced-motion preferences.

Animations must never block essential user interactions.

---

# 19. Security & Privacy

Implement:

- Secure password hashing.
- JWT expiration and refresh rotation.
- Role-based access control.
- API rate limiting.
- Input validation.
- SQL injection protection.
- CORS configuration.
- Secure file uploads.
- File type and size validation.
- Signed private file URLs.
- Secrets management.
- Audit logs.
- Payment webhook verification.
- Sensitive data encryption.
- Session invalidation.
- Authorization on every protected resource.

Never store secrets in frontend code or GitHub.

Never expose customer measurements, private images, CNIC documents or payment information to unauthorized users.

---

# 20. Testing Requirements

### Backend Testing

Use Pytest.

Test:

- Authentication.
- Authorization.
- User registration.
- Order creation.
- Order state transitions.
- Assignment algorithms.
- Workshop capacity.
- Deadline calculations.
- Measurement validation.
- Payment calculations.
- Commission calculations.
- Payout workflows.
- Notifications.
- WebSocket events.
- File upload security.

### Flutter Testing

For every application:

- Unit tests.
- ViewModel tests.
- Repository tests.
- Widget tests.
- Navigation tests.
- Integration tests.

### End-to-End Testing

Test complete workflows across applications.

Example:

```text
Customer Creates Order
        |
        v
Payment Confirmation
        |
        v
Admin / Assignment Engine
        |
        v
Tailor Receives Order
        |
        v
Tailor Accepts Order
        |
        v
Production Begins
        |
        v
Production Completed
        |
        v
Rider Assigned
        |
        v
Pickup From Workshop
        |
        v
Delivery To Customer
        |
        v
OTP Verification
        |
        v
Order Completed
        |
        v
Payment Settlement
        |
        v
Customer Review
```

Test failures, cancellations, reassignment, refunds and rescheduling as well.

Do not mark a feature completed just because its UI renders.

---

# 21. DevOps & Deployment

Use Docker and Docker Compose for local backend development.

Include:

- FastAPI application.
- PostgreSQL.
- Redis.
- Celery workers.
- Celery scheduler where required.
- Object storage service for local development.
- Database migration commands.

Prepare:

- Development environment.
- Staging environment.
- Production environment.
- Environment-specific configuration.
- GitHub Actions CI.
- Automated testing.
- Code quality checks.
- Database backup procedures.
- Logging and monitoring.
- Deployment documentation.

Never commit `.env` files or API secrets.

---

# 22. Documentation Requirements

Create and maintain the following documentation:

```text
docs/
│
├── PROJECT_OVERVIEW.md
├── SYSTEM_ARCHITECTURE.md
├── DATABASE_SCHEMA.md
├── API_DOCUMENTATION.md
├── AUTHENTICATION.md
├── RBAC.md
├── ORDER_WORKFLOW.md
├── ASSIGNMENT_ENGINE.md
├── MEASUREMENT_ENGINE.md
├── VIRTUAL_TRYON.md
├── PAYMENT_WORKFLOW.md
├── NOTIFICATION_SYSTEM.md
├── DEPLOYMENT.md
├── TESTING.md
├── DEVELOPMENT_PROGRESS.md
└── CHANGELOG.md
```

Create a root `CLAUDE.md` file or equivalent project instruction file for the coding agent.

It must contain:

- Project overview.
- Technology stack.
- Architecture rules.
- Folder structure.
- Development commands.
- Coding standards.
- Design system rules.
- Testing instructions.
- Current implementation status.
- Important architectural decisions.

Update documentation whenever the architecture or implementation changes.

---

# 23. Development Workflow & Progress Tracking

Work incrementally.

For every module:

1. Inspect its approved design.
2. Understand the business requirements.
3. Define the data model.
4. Implement backend logic.
5. Create API endpoints.
6. Write tests.
7. Document APIs.
8. Implement the frontend.
9. Connect APIs.
10. Test complete workflows.
11. Refactor.
12. Mark the module complete.

Maintain a development checklist.

Use the following statuses:

- Not Started.
- In Progress.
- Implemented.
- Tested.
- Verified.
- Blocked.

Do not mark a module as complete until it passes its acceptance criteria.

### Git Workflow

Use meaningful commits.

Examples:

```text
feat(auth): implement JWT authentication
feat(orders): implement order management
feat(assignments): add tailor recommendation engine
feat(measurements): integrate pose estimation
feat(admin): implement customer management
fix(payments): correct commission calculation
refactor(orders): separate workflow logic
test(assignments): add capacity validation tests
```

Do not place the entire project into one giant source file or one giant commit.

---

# 24. Important Rules for the Coding Agent

1. First inspect the complete repository.
2. Read all available documentation.
3. Inspect all available designs inside `design/`.
4. Preserve the existing StitchLink branding.
5. Do not randomly redesign approved screens.
6. Do not skip any planned screen.
7. Do not create static-only interfaces.
8. Do not use hardcoded demonstration data in production workflows.
9. Do not leave important buttons without functionality.
10. Do not fake API responses.
11. Do not use placeholder business logic.
12. Do not duplicate backend business rules in Flutter.
13. Do not expose secrets.
14. Do not ignore errors.
15. Do not skip testing.
16. Do not skip documentation.
17. Do not generate unnecessary files.
18. Do not refactor working modules without a reason.
19. Do not introduce a new framework without justification.
20. Keep each application independently buildable.

When an external integration requires credentials, implement the adapter, configuration, error handling and tests using mock providers. Document the required credentials instead of inventing them.

If a design or business requirement is genuinely ambiguous, document the decision and ask only when it affects a critical business rule.

---

# 25. Final Deliverables

At project completion, provide:

### Backend

- Complete Python source code.
- FastAPI application.
- PostgreSQL database.
- Alembic migrations.
- AI measurement module.
- Virtual try-on integration.
- Assignment engine.
- Background workers.
- WebSocket services.
- API documentation.
- Backend tests.

### Admin Dashboard

- Complete Flutter Web application.
- All 140 planned screen entries.
- Functional management modules.
- Analytics and reporting.
- Responsive desktop, tablet and mobile layouts.

### Customer App

- Complete Flutter application.
- All approved customer screens.
- Booking and checkout.
- Measurements.
- AI consultation.
- Virtual try-on.
- Tracking and communication.

### Tailor App

- Complete Flutter application.
- All 100 planned screen entries.
- Workshop management.
- Order management.
- Production workflow.
- Measurement management.
- Earnings and analytics.

### Rider App

- Complete Flutter application.
- All 96 planned screen entries.
- Pickup and delivery.
- GPS tracking.
- QR and OTP verification.
- Earnings and availability.

### Project Infrastructure

- Docker configuration.
- CI/CD workflows.
- Environment examples.
- Testing suites.
- Deployment documentation.
- Complete README.
- CLAUDE.md.
- Development progress report.

---

# 26. START IMPLEMENTATION

Begin with **PHASE 01 – BACKEND DEVELOPMENT ONLY**.

Your first actions must be:

1. Inspect the repository.
2. Inspect the complete `design/` directory.
3. Inspect existing documentation and source files.
4. Identify existing code that can be reused.
5. Produce the initial system architecture.
6. Produce the complete database ER diagram.
7. Produce the database table and relationship specification.
8. Prepare the backend folder structure.
9. Create the development environment.
10. Create the initial `CLAUDE.md`.
11. Create `docs/DEVELOPMENT_PROGRESS.md`.
12. Begin implementing the backend module by module.

Do not begin the Admin Dashboard or mobile applications yet.

Complete the backend, run tests, verify all APIs, update documentation and prepare a clear handoff report.

After backend approval, proceed to the Admin Dashboard, then Customer App, Tailor App and Rider App in the specified order.

**Final objective: Build a complete, production-ready, responsive StitchLink ecosystem with four independent Flutter frontends, one centralized Python backend, reliable AI integrations, consistent UI/UX and maintainable software architecture.**

---

## Owner instructions sent with the prompt (original wording)

प्रोजेक्ट का जितना भी डिज़ाइन है और सारी चीज़ें हैं ना, वो सारी की सारी पड़ी हुई हैं। डिज़ाइन नाम का फोल्डर है इसी डायरेक्टरी में, जो मैंने स्टिच लिंक की ओपन किया डिज़ाइन का, उसके अंदर ना एसेट्स नाम का एक फोल्डर, सारी ऐप्स के नाम के फोल्डर्स और एक एसेट्स नाम का फोल्डर। उस इन सब के अंदर एसेट्स के अंदर जितने भी यूज़ होंगे आइकन एसेट्स सारे के सारे पड़े हुए हैं, और जो हैं बाकी ऐप्स के डिज़ाइन हैं उनमें स्क्रीन्स के डिज़ाइन पड़े हुए हैं। सेम टिटो कॉपी उन्हीं को इम्प्लीमेंट करवाना डिज़ाइन में, और मेक श्योर कर लेना। और एक क्लाउड डॉट एम डी की फ़ाइल बनाना और सारी की सारी डिटेल उसमें ऐड करते जाना, कितना हुआ, क्या हुआ, क्या नहीं हुआ, सारी की सारी पहले इस प्रॉम्प्ट को रख लो उधर, मतलब कि इसकी अकॉर्डिंगली सारी उधर प्लान कर लो उसमें, और उसके बाद चेक करते जाना कि जो मतलब कि चेक वाली डॉट एम डी बना लेना ना, तो मतलब कि क्लाउड डॉट एम डी लहदा बना लेना, एक चेक वाली बना लेना। जो चीज़ें हो गई उनको चेक करते जाना, जो नहीं होंगी उनको रहने देना। ये करके तो फिर मुझे बताओ, और सबसे पहले स्टार्ट करो फेज़ 1 से, और फेज़ मेरे से नहीं पूछना। और जब एक कंप्लीट हो जाए तो ऑटोमेटिकली खुद ब खुद नेक्स्ट फेज़ स्टार्ट कर देना। मुझे सिर्फ एंड पे रिज़ल्ट चाहिए। ये करके बताओ मुझे इम्प्लीमेंट।
