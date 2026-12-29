$ErrorActionPreference = 'Stop'

$projectId = 'sigma-barbie'
$firestoreBase = "http://127.0.0.1:8081/v1/projects/$projectId/databases/(default)/documents"

function Read-Utf8Json {
    param([string]$Path)
    $json = [System.IO.File]::ReadAllText(
        $Path,
        [System.Text.Encoding]::UTF8
    )
    return $json | ConvertFrom-Json
}

function ConvertTo-FirestoreValue($value) {
    if ($null -eq $value) {
        return @{ nullValue = $null }
    }
    if ($value -is [bool]) {
        return @{ booleanValue = $value }
    }
    if ($value -is [int] -or $value -is [long]) {
        return @{ integerValue = $value.ToString() }
    }
    if ($value -is [double] -or $value -is [float]) {
        return @{ doubleValue = [double]$value }
    }
    if ($value -is [System.Collections.IDictionary]) {
        $fields = @{}
        foreach ($key in $value.Keys) {
            $fields[$key] = ConvertTo-FirestoreValue $value[$key]
        }
        return @{ mapValue = @{ fields = $fields } }
    }
    if ($value -is [System.Collections.IEnumerable] -and -not ($value -is [string])) {
        $items = @()
        foreach ($item in $value) {
            $items += ConvertTo-FirestoreValue $item
        }
        return @{ arrayValue = @{ values = $items } }
    }
    return @{ stringValue = $value.ToString() }
}

# Firestore Emulator chấp nhận "Bearer owner" để bỏ qua Security Rules khi seed.
$token = 'owner'
function Write-FirestoreDocument {
    param(
        [string]$Collection,
        [string]$DocumentId,
        [System.Collections.IDictionary]$Data,
        [string]$Token
    )

    $fields = @{}
    foreach ($key in $Data.Keys) {
        $fields[$key] = ConvertTo-FirestoreValue $Data[$key]
    }
    $body = @{ fields = $fields } | ConvertTo-Json -Depth 20
    Invoke-RestMethod `
        -Method Patch `
        -Uri "$firestoreBase/$Collection/$DocumentId" `
        -Headers @{ Authorization = "Bearer $Token" } `
        -ContentType 'application/json' `
        -Body $body | Out-Null
}

$assetSets = @{
    services = 'services.json'
    products = 'products.json'
    hairstyles = 'hairstyles.json'
    barbers = 'barbers.json'
}

foreach ($collection in $assetSets.Keys) {
    $path = Join-Path $PSScriptRoot "..\assets\data\$($assetSets[$collection])"
    $items = Read-Utf8Json $path
    foreach ($item in $items) {
        $data = @{}
        foreach ($property in $item.PSObject.Properties) {
            if ($property.Name -ne 'id') {
                $data[$property.Name] = $property.Value
            }
        }
        Write-FirestoreDocument `
            -Collection $collection `
            -DocumentId $item.id `
            -Data $data `
            -Token $token
    }
    Write-Host "Seeded $collection"
}

$shop = Read-Utf8Json (Join-Path $PSScriptRoot '..\assets\data\shop_info.json')
$shopData = @{}
foreach ($property in $shop.PSObject.Properties) {
    $shopData[$property.Name] = $property.Value
}
Write-FirestoreDocument -Collection 'shop' -DocumentId 'info' -Data $shopData -Token $token

$timeSlots = Read-Utf8Json (Join-Path $PSScriptRoot '..\assets\data\time_slots.json')
foreach ($slot in $timeSlots) {
    Write-FirestoreDocument `
        -Collection 'timeSlots' `
        -DocumentId $slot.id `
        -Data @{ time = $slot.time; period = $slot.period } `
        -Token $token
}

Write-FirestoreDocument `
    -Collection 'shop' `
    -DocumentId 'homeImages' `
    -Data @{ images = @('assets/images/home-hero.avif') } `
    -Token $token

Write-Host 'Firebase Emulator seeding complete.'
