from django.contrib import admin
from django.urls import path

from myapp import views

urlpatterns = [
    path("", views.home, name="home"),
    path("healthz", views.health, name="health"),
    path("readyz", views.ready, name="ready"),
    path("admin/", admin.site.urls),
]
