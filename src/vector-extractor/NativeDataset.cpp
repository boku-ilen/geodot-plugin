#include "NativeDataset.h"
#include "NativeLayer.h"


NativeDataset::NativeDataset(std::string path, bool write_access, bool thread_safe_raster)
    : path(path), write_access(write_access) {
    unsigned int open_access = write_access ? GDAL_OF_UPDATE : GDAL_OF_READONLY;

    // Note: Rasters opened for writing are not thread safe!
    if (thread_safe_raster && !write_access) {
        open_access |= GDAL_OF_RASTER | GDAL_OF_THREAD_SAFE;
    }

    dataset = (GDALDataset *)GDALOpenEx(path.c_str(), open_access, nullptr, nullptr, nullptr);
}

NativeDataset::~NativeDataset() {
    GDALClose(dataset);
}


std::vector<std::string> NativeDataset::get_raster_layer_names() {
    std::vector<std::string> names;

    CSLConstList subdataset_metadata = dataset->GetMetadata("SUBDATASETS");

    // This metadata is formated like this:
    // SUBDATASET_1_NAME=GPKG:/path/to/geopackage.gpkg:dhm
    // SUBDATASET_1_DESC=dhm - dhm
    // SUBDATASET_2_NAME=GPKG:/path/to/geopackage.gpkg:ndom
    // SUBDATASET_2_DESC=ndom - ndom
    // We want every second line (since that has the name), and only the portion after the last ':'.

    if (subdataset_metadata != nullptr) {
        for (int i = 0; subdataset_metadata[i] != nullptr; i += 2) {
            std::string subdataset_name(subdataset_metadata[i]); // char* to std::string
            size_t last_colon = subdataset_name.find_last_of(
                ':'); // Find the last colon, which separates the path from the subdataset name
            subdataset_name =
                subdataset_name.substr(last_colon + 1); // Add 1 so the ':' isn't included

            names.emplace_back(subdataset_name);
        }
    }

    return names;
}

std::vector<std::string> NativeDataset::get_raster_band_descriptions() {
    std::vector<std::string> result;
    if (!this->is_valid()) {
        return result;
    }
    int total_raster_bands = this->dataset->GetRasterCount();
    for (int i = 1; i < total_raster_bands + 1; i++) {
        GDALRasterBand *band = this->dataset->GetRasterBand(i);
        std::string description(band->GetDescription());
        result.emplace_back(description);
    }
    return result;
}

bool NativeDataset::has_layer(const char *name) const {
    return dataset->GetLayerByName(name) != NULL;
}

std::shared_ptr<NativeLayer> NativeDataset::get_sql_layer(const char *query) const {
    return std::make_shared<NativeLayer>(dataset->ExecuteSQL(query, nullptr, nullptr));
}

std::shared_ptr<NativeLayer> NativeDataset::get_layer(const char *name) const {
    return std::make_shared<NativeLayer>(dataset->GetLayerByName(name));
}

std::shared_ptr<NativeDataset> NativeDataset::get_subdataset(const char *name, bool subdataset_write_access, bool subdataset_thread_safe_raster) const {
    // TODO: Hardcoded for the way GeoPackages work - do we want to support others too?
    return std::make_shared<NativeDataset> (("GPKG:" + path + std::string(":") + std::string(name)).c_str(),
                             subdataset_write_access, subdataset_thread_safe_raster);
}

std::shared_ptr<NativeDataset> NativeDataset::clone() {
    return std::make_shared<NativeDataset> (path, write_access, dataset->IsThreadSafe(GDAL_OF_RASTER));
}

bool NativeDataset::is_valid() const {
    // No dataset at all?
    if (dataset == nullptr) { return false; }

    return true;
}

int NativeDataset::get_epsg_code() const {
    if (!dataset) return -1;
    const OGRSpatialReference* sr = dataset->GetSpatialRef();
    if (!sr) return -1;

    // Attempt to compute EPSG codes
    
    OGRSpatialReference srCopy(*sr);
    srCopy.AutoIdentifyEPSG();
    const char* authName = srCopy.GetAuthorityName(nullptr);
    const char* authCode = srCopy.GetAuthorityCode(nullptr);

    if (authName && authCode && std::string(authName) == "EPSG")
        return std::stoi(authCode);
    return -1;
}
