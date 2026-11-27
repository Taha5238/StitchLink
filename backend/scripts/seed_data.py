"""Reference data taken from the approved designs. Prices are starting values editable by admins."""

# code, label, section, min_cm, max_cm, guide
FIELDS = [
    ("neck", "Neck", "upper", 20, 65, "Around the base of the neck, with one finger under the tape."),
    ("shoulder", "Shoulder", "upper", 22, 70, "From one shoulder edge to the other, across the back."),
    ("chest", "Chest", "upper", 45, 180, "Around the fullest part of the chest, tape level."),
    ("armhole", "Armhole", "upper", 18, 80, "Around the shoulder joint, through the underarm."),
    ("sleeve", "Sleeve", "upper", 8, 90, "From the shoulder edge to the wrist, arm relaxed."),
    ("length", "Length", "upper", 30, 170, "From the base of the neck down to the desired hem."),
    ("waist", "Waist", "lower", 40, 180, "Around the natural waistline."),
    ("hip", "Hip", "lower", 45, 190, "Around the fullest part of the hips."),
    ("thigh", "Thigh", "lower", 22, 110, "Around the fullest part of the thigh."),
    ("trouser_length", "Trouser Length", "lower", 30, 140, "From the waist down to the ankle."),
]
UPPER = ["neck", "shoulder", "chest", "armhole", "sleeve", "length"]
LOWER = ["waist", "hip", "thigh", "trouser_length"]
SUIT = UPPER + LOWER

# slug, name, audience, required fields, optional fields
GARMENTS = [
    ("shirt", "Shirt", "men", ["neck", "shoulder", "chest", "sleeve", "length"], ["armhole", "waist"]),
    (
        "shalwar-kameez",
        "Shalwar Kameez",
        "unisex",
        ["shoulder", "chest", "sleeve", "length", "waist", "trouser_length"],
        ["neck", "armhole", "hip", "thigh"],
    ),
    ("kurta", "Kurta", "unisex", ["neck", "shoulder", "chest", "sleeve", "length"], ["armhole", "waist", "hip"]),
    (
        "suit",
        "Suit",
        "men",
        ["shoulder", "chest", "sleeve", "length", "waist", "trouser_length"],
        ["neck", "armhole", "hip", "thigh"],
    ),
    ("waistcoat", "Waistcoat", "men", ["shoulder", "chest", "waist", "length"], ["neck"]),
    ("coat", "Coat", "unisex", ["shoulder", "chest", "sleeve", "length"], ["neck", "armhole", "waist", "hip"]),
    ("trouser", "Trouser", "unisex", ["waist", "hip", "trouser_length"], ["thigh"]),
    ("jeans", "Jeans", "unisex", ["waist", "hip", "trouser_length"], ["thigh"]),
    ("jacket", "Jacket", "unisex", ["shoulder", "chest", "sleeve", "length"], ["neck", "waist"]),
    ("dress", "Dress", "women", ["shoulder", "chest", "waist", "hip", "length"], ["neck", "sleeve", "armhole"]),
    ("frock", "Frock", "women", ["shoulder", "chest", "waist", "length"], ["neck", "sleeve", "armhole", "hip"]),
    ("blouse", "Blouse", "women", ["shoulder", "chest", "waist", "length"], ["neck", "sleeve", "armhole"]),
    (
        "three-piece-suit",
        "3 Piece Suit",
        "women",
        ["shoulder", "chest", "waist", "hip", "sleeve", "length", "trouser_length"],
        ["neck", "armhole", "thigh"],
    ),
    (
        "sherwani",
        "Sherwani",
        "men",
        ["neck", "shoulder", "chest", "sleeve", "length", "waist"],
        ["armhole", "hip"],
    ),
]

CATEGORIES = [
    ("stitching", "Stitching", "shirt", "New garments stitched to your measurements."),
    ("alteration", "Alteration", "scissors", "Resize and refit your existing clothes."),
    ("custom-design", "Custom Design", "mannequin", "Made-to-order designer outfits."),
    ("repair", "Repair & Fixing", "needle", "Repairs, restyling and fixes."),
]

# name, garment slug, category, order type, price, min, max, min_days, max_days, hours
STITCHING = [
    ("Shirt Stitching", "shirt", 2200, 1500, 4000, 5, 7, 6),
    ("Shalwar Kameez Stitching", "shalwar-kameez", 2500, 2000, 4000, 2, 3, 8),
    ("Kurta Stitching", "kurta", 2100, 1500, 4000, 3, 5, 6),
    ("2 Piece Suit Stitching", "suit", 3500, 3000, 9000, 2, 4, 14),
    ("Waistcoat Stitching", "waistcoat", 2500, 1800, 5000, 3, 5, 6),
    ("Coat Stitching", "coat", 8000, 5000, 12000, 7, 10, 18),
    ("Trouser Stitching", "trouser", 1500, 1000, 3000, 2, 4, 4),
    ("Dress Stitching", "dress", 3500, 2500, 8000, 4, 6, 10),
    ("Frock Stitching", "frock", 3200, 2000, 7000, 4, 6, 8),
    ("Blouse Stitching", "blouse", 1800, 1500, 3000, 1, 2, 4),
    ("3 Piece Suit Stitching", "three-piece-suit", 4500, 4000, 6000, 3, 5, 14),
    ("Sherwani Stitching", "sherwani", 6500, 5000, 20000, 7, 10, 24),
]
ALTERATION = [
    (f"{name} Alteration", slug, 500, 300, 2000, 2, 5, 2)
    for slug, name, *_ in GARMENTS
    if slug not in ("sherwani",)
]

# order type, garment slug or None, group, [(name, price)]
OPTIONS = [
    (
        "stitching",
        "shirt",
        "neck",
        [("Classic", 0), ("Mandarin", 100), ("Band", 100), ("V-Neck", 100), ("Henley", 150), ("Custom", 300)],
    ),
    (
        "stitching",
        "shirt",
        "shirt_style",
        [
            ("Formal Shirt", 0),
            ("Casual Shirt", 0),
            ("Dress Shirt", 200),
            ("Denim Shirt", 200),
            ("Party Shirt", 200),
        ],
    ),
    ("stitching", None, "sleeves", [("Full Sleeves", 0), ("Half Sleeves", 0), ("Three Quarter", 0)]),
    ("stitching", None, "collar", [("Standard", 0), ("Spread", 100), ("Button Down", 100), ("No Collar", 0)]),
    ("stitching", None, "fit", [("Regular Fit", 0), ("Slim Fit", 0), ("Loose Fit", 0)]),
    ("stitching", None, "extras", [("Add Pocket", 100), ("Add Embroidery", 800)]),
    (
        "alteration",
        None,
        "alteration_type",
        [
            ("Shorten Length", 0),
            ("Tighten Fitting", 50),
            ("Loosen Fitting", 100),
            ("Sleeve Adjustment", 100),
            ("Waist Adjustment", 100),
            ("Resize Garment", 300),
            ("Repair", 150),
            ("Other (Custom)", 200),
        ],
    ),
]
FABRICS = [("Cotton", 600), ("Wash & Wear", 750), ("Premium Lawn", 900), ("Linen", 1200), ("Raw Silk", 2200)]
# order type, code, min days, max days, extra charge
URGENCY = [
    ("stitching", "normal", 5, 7, 0),
    ("stitching", "fast", 3, 4, 200),
    ("stitching", "express", 1, 2, 500),
    ("alteration", "normal", 3, 5, 0),
    ("alteration", "fast", 1, 2, 200),
    ("alteration", "express", 0, 0, 500),
]
SERVICE_AREAS = {
    "Lahore": ["Gulberg III", "Johar Town", "Model Town", "DHA Phase 5", "Cantt", "Garden Town", "Iqbal Town"],
    "Karachi": ["Clifton", "DHA", "Gulshan-e-Iqbal", "North Nazimabad"],
    "Islamabad": ["F-7", "F-10", "G-9", "I-8"],
}
PROMPTS = [
    ("wedding", "Design a classy wedding sherwani with modern touch"),
    ("formal", "Suggest a formal shirt design for office wear"),
    ("traditional", "Give me a stylish kurta design for Eid"),
    ("casual", "Design a casual summer outfit with light fabric"),
    ("traditional", "Show me traditional outfit ideas for a family event"),
]
AI_RULES = [("failure_rate", 5, 30), ("latency", 5000, 30), ("error_spike", 10, 10), ("usage", 90, 1440)]

FAQS = {
    "customer": [
        (
            "orders",
            "How do I place a stitching order?",
            "Choose New Stitching, pick your garment, fabric, design and measurements, select a deadline and a "
            "tailor (or let StitchLink assign one), then schedule pickup and confirm.",
        ),
        (
            "orders",
            "Can I request an alteration?",
            "Yes. Choose Alteration, upload photos of the garment, select the changes and book a pickup.",
        ),
        (
            "fittings",
            "How does the fitting work?",
            "Once your tailor starts work you can book a fitting at the shop, or at home if the tailor offers it.",
        ),
        (
            "orders",
            "When will my order be delivered?",
            "Your order shows its due date and live status. A rider delivers it after the quality check.",
        ),
        (
            "orders",
            "Can I cancel or change my order?",
            "Before a tailor accepts, cancellation is immediate. Afterwards, send a cancellation request.",
        ),
        ("support", "How do I contact support?", "Open Help & Support to chat, call, email or raise a ticket."),
    ],
    "tailor": [
        (
            "orders",
            "How do I receive new orders?",
            "Keep order acceptance on, set your working hours and capacity, and respond to requests in time.",
        ),
        (
            "earnings",
            "How much commission is deducted?",
            "The platform commission is shown on every order's payment details before and after completion.",
        ),
        (
            "earnings",
            "How do I withdraw my earnings?",
            "Add a bank or mobile wallet account, then request a withdrawal from the payout dashboard.",
        ),
    ],
    "rider": [
        (
            "orders",
            "How do I accept a pickup or delivery request?",
            "Go online, open New Requests and accept before the request expires.",
        ),
        (
            "earnings",
            "When do I receive my earnings?",
            "Earnings are added to your wallet as soon as a trip is completed.",
        ),
        (
            "earnings",
            "How can I withdraw my earnings?",
            "Add your bank account and request a withdrawal from the Earnings tab.",
        ),
        (
            "account",
            "How do I update my vehicle details?",
            "Edit your vehicle in Profile. A different vehicle must be verified again.",
        ),
        (
            "orders",
            "What should I do if I can't complete a delivery?",
            "Mark the delivery as not completed with a reason. The customer can then reschedule.",
        ),
        (
            "account",
            "How is my performance rating calculated?",
            "It uses customer ratings, on-time completion and the share of trips completed.",
        ),
    ],
}
LEGAL_NOTICE = "Draft text - have it reviewed by a qualified lawyer before launch.\n\n"
PAGES = {
    "terms": (
        "Terms & Conditions",
        LEGAL_NOTICE
        + "1. Use of Service\nStitchLink connects customers with independent tailors and riders. Accounts must "
        "hold accurate information and must not be shared.\n\n2. Orders & Payments\nPrices are shown before "
        "you confirm an order. Measurements you approve are used for stitching.\n\n3. Cancellations & "
        "Refunds\nOrders may be cancelled free of charge before a tailor accepts them. Later requests are "
        "reviewed and may be refunded fully or partly depending on work already done.",
    ),
    "privacy": (
        "Privacy Policy",
        LEGAL_NOTICE
        + "1. Information We Collect\nContact details, addresses, measurements, order photos, body photos "
        "you submit for AI measurement or try-on, and location during pickups and deliveries.\n\n2. How We "
        "Use Your Data\nTo fulfil orders, verify partners, process payments and keep the platform safe. "
        "Body photos are processed only with your consent and deleted automatically after the retention "
        "period.\n\n3. Data Security\nPrivate files are access controlled and sensitive identifiers are "
        "encrypted. You may export or delete your data from the app.",
    ),
    "about": (
        "About StitchLink",
        "StitchLink is a tailoring platform that makes stitching, alterations, "
        "fittings and delivery simple, smart and reliable.",
    ),
}
