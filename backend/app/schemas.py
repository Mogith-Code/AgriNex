"""What the API takes and gives back."""
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

Season = Literal["Yala", "Maha"]
Name = Field(max_length=40)


class In(BaseModel):
    model_config = ConfigDict(extra="forbid", allow_inf_nan=False)


class Readings(In):
    """Live device values. Leave out a sensor that has no reading."""
    moisture: float | None = Field(None, ge=0, le=100)
    ph: float | None = Field(None, ge=0, le=14)
    soilTemp: float | None = Field(None, ge=-10, le=70)
    airTemp: float | None = Field(None, ge=-10, le=60)
    humidity: float | None = Field(None, ge=0, le=100)
    rainfall: float | None = Field(None, ge=0, le=5000)


class SoilReport(In):
    N: float = Field(ge=0, le=1000, description="kg/ha")
    P: float = Field(ge=0, le=1000, description="kg/ha")
    K: float = Field(ge=0, le=2000, description="kg/ha")
    pH: float = Field(ge=3, le=10)
    EC: float | None = Field(None, ge=0, le=20, description="dS/m")


class CropRequest(In):
    fieldId: str = Field(max_length=100)
    season: Season
    lastCrop: str | None = Name
    cropBefore: str | None = Field(None, max_length=40, description="The crop two seasons ago")
    readings: Readings | None = None
    soilReport: SoilReport | None = Field(None, description="Used until reports are stored in Firestore")
    soilReportId: str | None = Field(None, max_length=100)


class FertilizerRequest(In):
    crop: str = Name
    N: float | None = Field(None, ge=0, le=1000)
    P: float | None = Field(None, ge=0, le=1000)
    K: float | None = Field(None, ge=0, le=2000)
    moisture: float | None = Field(None, ge=0, le=100)
    temperature: float | None = Field(None, ge=-10, le=60)
    humidity: float | None = Field(None, ge=0, le=100)
    soilType: str | None = Field(None, max_length=40)


class WateringRequest(In):
    crop: str = Name
    moisture: float | None = Field(None, ge=0, le=100)
    soilTemp: float | None = Field(None, ge=-10, le=70)


class Dose(BaseModel):
    when: str
    product: str
    kgPerAcre: float


class Fertilizer(BaseModel):
    crop: str
    source: str
    schedule: list[Dose]
    note: str
    reference: str
    suggestedProduct: str | None = None


class Crop(BaseModel):
    crop: str
    score: int = Field(description="Soil match, 0 to 100")
    source: str
    reasons: list[str]
    watch: list[str] = Field(description="Things that do not fit well")
    days: str | None
    waterNeed: str
    target: tuple[int, int]
    tips: str
    schedule: list[Dose]


class PlanSeason(BaseModel):
    season: str
    crop: str
    reason: str
    target: tuple[int, int]


class CropAdvice(BaseModel):
    source: str = Field(description="rules or trained")
    basedOn: Literal["sensors", "soil report"]
    results: list[Crop]
    avoid: list[str]
    avoidReason: str
    plan: list[PlanSeason]


class Watering(BaseModel):
    source: str
    needsWater: bool | None
    target: tuple[int, int]
    reason: str


class RainDay(BaseModel):
    date: str
    rainMm: float | None
    chance: int | None


class Weather(BaseModel):
    days: list[RainDay]
    totalMm: float
    provider: str = "Open-Meteo"
