// Storage account for siwek.cloud media (podcast audio): large files that should not live in the repo.
// One container, anonymous read of individual blobs only (no listing). Pages link to the blob URL directly;
// plain <audio> playback needs no CORS, and Blob Storage honors Range requests, so seeking works.
// Not free: pennies for storage, plus egress when people listen.
//
//   az deployment group create -g rg-siwek-cloud -f infra/media-storage.bicep
//
// Upload (sets the MIME type the player needs):
//   az storage blob upload --account-name stsiwekcloudmedia -c media -n <file>.m4a -f <local file> \
//     --content-type audio/mp4 --content-cache-control "public, max-age=86400"

@description('Storage account name (globally unique, 3-24 lowercase letters and digits).')
param name string = 'stsiwekcloudmedia'

@description('Custom domain in front of the blob endpoint (proxied through Cloudflare).')
param customDomain string = 'media.siwek.cloud'

@description('Region. Same as the rest of the site.')
param location string = 'westeurope'

resource account 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: name
  location: location
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    accessTier: 'Hot'
    allowBlobPublicAccess: true
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    // media.siwek.cloud is a proxied Cloudflare CNAME to this account. Validation goes through the
    // DNS-only record asverify.media -> asverify.<account>.blob.core.windows.net (useSubDomainName).
    // Azure has no certificate for this name: Cloudflare must reach the origin in "Full" (not strict) mode.
    customDomain: {
      name: customDomain
      useSubDomainName: true
    }
  }
  tags: {
    workload: 'siwek.cloud'
  }
}

resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: account
  name: 'default'
  properties: {
    // Anonymous requests carry no x-ms-version, and the legacy default version answers
    // "Range: bytes=0-" with a plain 200 and no Accept-Ranges, so browsers refuse to seek.
    defaultServiceVersion: '2023-11-03'
  }
}

resource media 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobs
  name: 'media'
  properties: {
    publicAccess: 'Blob'
  }
}

@description('Base URL for files in the media container.')
output mediaBaseUrl string = 'https://${customDomain}/media/'
