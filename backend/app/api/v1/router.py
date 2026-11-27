"""Every versioned route in one place."""

from fastapi import APIRouter

from app.modules.ai_consultation.router import admin as ai_consultation_admin
from app.modules.ai_consultation.router import router as ai_consultation
from app.modules.ai_measurements.router import router as ai_measurements
from app.modules.analytics.router import admin as analytics_admin
from app.modules.analytics.router import ai as ai_monitoring
from app.modules.analytics.router import tailor as analytics
from app.modules.assignments.router import admin as assignments_admin
from app.modules.assignments.router import router as assignments
from app.modules.authentication.router import router as authentication
from app.modules.catalog.router import admin_router as catalog_admin
from app.modules.catalog.router import router as catalog
from app.modules.customers.router import router as customers
from app.modules.deadlines.router import admin as deadlines_admin
from app.modules.deadlines.router import tailor as deadlines
from app.modules.files.router import router as files
from app.modules.logistics.router import admin as operations_admin
from app.modules.logistics.router import tasks, tracking
from app.modules.measurements.router import router as measurements
from app.modules.messaging.router import router as messaging
from app.modules.notifications.router import admin as notifications_admin
from app.modules.notifications.router import router as notifications
from app.modules.orders.router import router as orders
from app.modules.payments.router import admin as finance_admin
from app.modules.payments.router import payments, wallet
from app.modules.platform.orders_router import router as orders_admin
from app.modules.platform.people_router import customers as customers_admin
from app.modules.platform.people_router import riders as riders_admin
from app.modules.platform.people_router import tailors as tailors_admin
from app.modules.platform.router import admin as platform_admin
from app.modules.platform.router import public as platform
from app.modules.production.router import fittings, production, revisions
from app.modules.reviews.router import router as reviews
from app.modules.riders.router import router as riders
from app.modules.support.router import admin as support_admin
from app.modules.support.router import router as support
from app.modules.tailors.router import tailors, workshops
from app.modules.users.router import router as users
from app.modules.virtual_tryon.router import admin as tryon_admin
from app.modules.virtual_tryon.router import router as tryon
from app.websocket.endpoint import router as realtime

api = APIRouter()
for module_router in (
    authentication,
    users,
    files,
    platform,
    catalog,
    customers,
    tailors,
    workshops,
    riders,
    measurements,
    ai_measurements,
    ai_consultation,
    tryon,
    orders,
    assignments,
    production,
    fittings,
    revisions,
    tasks,
    tracking,
    payments,
    wallet,
    notifications,
    messaging,
    reviews,
    support,
    deadlines,
    analytics,
    customers_admin,
    tailors_admin,
    riders_admin,
    orders_admin,
    assignments_admin,
    operations_admin,
    deadlines_admin,
    finance_admin,
    analytics_admin,
    ai_monitoring,
    ai_consultation_admin,
    tryon_admin,
    catalog_admin,
    notifications_admin,
    support_admin,
    platform_admin,
    realtime,
):
    api.include_router(module_router)
