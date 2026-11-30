#include "itklib_internal.hpp"

#include "itkExtractImageFilter.h"
#include "itkGDCMImageIO.h"
#include "itkGDCMImageIOFactory.h"
#include "itkGDCMSeriesFileNames.h"
#include "itkImage.h"
#include "itkImageFileReader.h"
#include "itkImageFileWriter.h"
#include "itkImageIOBase.h"
#include "itkImageIOFactory.h"
#include "itkImageSeriesReader.h"
#include "itkMetaImageIOFactory.h"
#include "itkNiftiImageIOFactory.h"
#include "itkNrrdImageIOFactory.h"
#include "itkPNGImageIOFactory.h"
#include "itkImageToImageFilter.h"

#include <cstdint>
#include <string>
#include <vector>

namespace {

template <typename Pixel, unsigned Dimension>
using Image_Type = itk::Image<Pixel, Dimension>;

void
register_image_io ()
{
  static bool once = false;
  if (once)
    {
      return;
    }
  once = true;
  itk::NiftiImageIOFactory::RegisterOneFactory ();
  itk::MetaImageIOFactory::RegisterOneFactory ();
  itk::NrrdImageIOFactory::RegisterOneFactory ();
  itk::PNGImageIOFactory::RegisterOneFactory ();
  itk::GDCMImageIOFactory::RegisterOneFactory ();
}

int
component_to_pixel (itk::ImageIOBase::IOComponentEnum component, unsigned components)
{
  if (components != 1)
    {
      return 0;
    }
  using Enum = itk::ImageIOBase::IOComponentEnum;
  switch (component)
    {
    case Enum::UCHAR:
      return ITKLIB_UINT8;
    case Enum::CHAR:
      return ITKLIB_INT8;
    case Enum::USHORT:
      return ITKLIB_UINT16;
    case Enum::SHORT:
      return ITKLIB_INT16;
    case Enum::UINT:
      return ITKLIB_UINT32;
    case Enum::INT:
      return ITKLIB_INT32;
    case Enum::ULONG:
    case Enum::ULONGLONG:
      return ITKLIB_UINT64;
    case Enum::LONG:
    case Enum::LONGLONG:
      return ITKLIB_INT64;
    case Enum::FLOAT:
      return ITKLIB_FLOAT32;
    case Enum::DOUBLE:
      return ITKLIB_FLOAT64;
    default:
      return 0;
    }
}

void
copy_geometry (const itk::ImageBase<3> * image, unsigned * dimension, uint64_t * size,
               double * spacing, double * origin, double * direction)
{
  const auto region = image->GetLargestPossibleRegion ();
  *dimension = 3;
  for (unsigned axis = 0; axis < 3; ++axis)
    {
      size[axis] = region.GetSize (axis);
      spacing[axis] = image->GetSpacing ()[axis];
      origin[axis] = image->GetOrigin ()[axis];
    }
  const auto & matrix = image->GetDirection ();
  for (unsigned row = 0; row < 3; ++row)
    {
      for (unsigned column = 0; column < 3; ++column)
        {
          direction[row * 3 + column] = matrix (row, column);
        }
    }
}

std::vector<std::string>
series_files (const char * directory)
{
  auto names = itk::GDCMSeriesFileNames::New ();
  names->SetDirectory (directory);
  const auto & uids = names->GetSeriesUIDs ();
  if (uids.empty ())
    {
      throw itklib_status{ITKLIB_E_ITK, "DICOM directory has no series",
                          "itklib_dicom_series_set_directory"};
    }
  const auto & files = names->GetFileNames (uids.front ());
  if (files.empty ())
    {
      throw itklib_status{ITKLIB_E_ITK, "DICOM series has no files",
                          "itklib_dicom_series_set_directory"};
    }
  return files;
}

template <typename Pixel, unsigned Dimension>
void
factory_writer_new (itklib_object ** out)
{
  auto writer = itk::ImageFileWriter<Image_Type<Pixel, Dimension>>::New ();
  *out = itklib_adopt (writer.GetPointer (), Itklib_Pixel<Pixel>::Id, Dimension,
                       ITKLIB_CLASS_WRITER, true);
}

template <typename Pixel>
void
dicom_new (itklib_object ** out)
{
  using Reader = itk::ImageSeriesReader<Image_Type<Pixel, 3>>;
  auto reader = Reader::New ();
  reader->SetImageIO (itk::GDCMImageIO::New ());
  *out = itklib_adopt (reader.GetPointer (), Itklib_Pixel<Pixel>::Id, 3,
                       ITKLIB_CLASS_SERIES, true);
}

template <typename Pixel>
void
dicom_set_directory (itklib_object * reader, const char * path)
{
  using Reader = itk::ImageSeriesReader<Image_Type<Pixel, 3>>;
  auto * concrete = dynamic_cast<Reader *> (reader->obj);
  if (concrete == nullptr || reader->klass != ITKLIB_CLASS_SERIES
      || reader->pixel != Itklib_Pixel<Pixel>::Id)
    {
      throw itklib_status{ITKLIB_E_ARG, "handle is not a DICOM series reader",
                          "itklib_dicom_series_set_directory"};
    }
  concrete->SetFileNames (series_files (path));
}

/* Collapse one axis of a 3D image. Size 0 on that axis is ITK's signal
   to drop the dimension. */
template <typename Pixel>
class Slice_Filter
  : public itk::ImageToImageFilter<Image_Type<Pixel, 3>, Image_Type<Pixel, 2>>
{
public:
  using Self = Slice_Filter;
  using Superclass =
    itk::ImageToImageFilter<Image_Type<Pixel, 3>, Image_Type<Pixel, 2>>;
  using Pointer = itk::SmartPointer<Self>;

  itkNewMacro (Self);
  itkTypeMacro (Slice_Filter, ImageToImageFilter);

  void SetSlice (unsigned axis, int64_t index)
  {
    if (axis > 2)
      {
        throw itklib_status{ITKLIB_E_ARG, "slice axis must be 0, 1, or 2",
                            "itklib_slice_set"};
      }
    axis_ = axis;
    index_ = index;
    this->Modified ();
  }

protected:
  Slice_Filter () = default;
  ~Slice_Filter () override = default;

  void GenerateOutputInformation () override
  {
    /* ProcessObject copies every input onto every output. A 3D volume
       cannot be copied onto a 2D image, so this override does not call
       the superclass. */
    auto * input = this->GetInput ();
    auto * output = this->GetOutput ();
    if (input == nullptr || output == nullptr)
      {
        return;
      }
    const auto in_region = input->GetLargestPossibleRegion ();
    typename Image_Type<Pixel, 2>::IndexType index;
    typename Image_Type<Pixel, 2>::SizeType size;
    typename Image_Type<Pixel, 2>::SpacingType spacing;
    typename Image_Type<Pixel, 2>::PointType origin;
    typename Image_Type<Pixel, 2>::DirectionType direction;
    index.Fill (0);
    unsigned out_axis = 0;
    for (unsigned axis = 0; axis < 3; ++axis)
      {
        if (axis == axis_)
          {
            continue;
          }
        size[out_axis] = in_region.GetSize (axis);
        spacing[out_axis] = input->GetSpacing ()[axis];
        origin[out_axis] = input->GetOrigin ()[axis];
        ++out_axis;
      }
    unsigned out_row = 0;
    for (unsigned row = 0; row < 3; ++row)
      {
        if (row == axis_)
          {
            continue;
          }
        unsigned out_column = 0;
        for (unsigned column = 0; column < 3; ++column)
          {
            if (column == axis_)
              {
                continue;
              }
            direction (out_row, out_column) = input->GetDirection () (row, column);
            ++out_column;
          }
        ++out_row;
      }
    typename Image_Type<Pixel, 2>::RegionType region;
    region.SetIndex (index);
    region.SetSize (size);
    output->SetSpacing (spacing);
    output->SetOrigin (origin);
    output->SetDirection (direction);
    output->SetLargestPossibleRegion (region);
  }

  void GenerateData () override
  {
    using Extract =
      itk::ExtractImageFilter<Image_Type<Pixel, 3>, Image_Type<Pixel, 2>>;
    auto extract = Extract::New ();
    extract->SetInput (this->GetInput ());
    extract->SetDirectionCollapseToSubmatrix ();
    auto region = this->GetInput ()->GetLargestPossibleRegion ();
    auto size = region.GetSize ();
    auto index = region.GetIndex ();
    if (static_cast<int64_t> (index[axis_]) > index_
        || index_ >= static_cast<int64_t> (index[axis_])
                       + static_cast<int64_t> (size[axis_]))
      {
        throw itklib_status{ITKLIB_E_ARG, "slice index is outside the volume",
                            "itklib_slice_set"};
      }
    size[axis_] = 0;
    index[axis_] = index_;
    region.SetSize (size);
    region.SetIndex (index);
    extract->SetExtractionRegion (region);
    extract->Update ();
    this->GraftOutput (extract->GetOutput ());
  }

private:
  unsigned axis_ = 2;
  int64_t index_ = 0;
};

template <typename Pixel>
void
slice_new (itklib_object ** out)
{
  auto filter = Slice_Filter<Pixel>::New ();
  *out = itklib_adopt (filter.GetPointer (), Itklib_Pixel<Pixel>::Id, 3,
                       ITKLIB_CLASS_SLICE, true, static_cast<itklib_pixel_id> (0), 2);
}

template <typename Pixel>
void
slice_set (itklib_object * filter, unsigned axis, int64_t index)
{
  auto * concrete = dynamic_cast<Slice_Filter<Pixel> *> (filter->obj);
  if (concrete == nullptr || filter->klass != ITKLIB_CLASS_SLICE
      || filter->pixel != Itklib_Pixel<Pixel>::Id)
    {
      throw itklib_status{ITKLIB_E_ARG, "handle is not a slice filter",
                          "itklib_slice_set"};
    }
  concrete->SetSlice (axis, index);
}

void
fill_probe (itk::ImageIOBase * io, unsigned * dimension, uint64_t * size,
            double * spacing, double * origin, double * direction, int * pixel_id,
            int * components)
{
  const unsigned dims = io->GetNumberOfDimensions ();
  if (dims < 2 || dims > 4)
    {
      throw itklib_status{ITKLIB_E_UNSUPPORTED, "image dimension is outside 2..4",
                          "itklib_probe_image"};
    }
  *dimension = dims;
  *components = static_cast<int> (io->GetNumberOfComponents ());
  *pixel_id = component_to_pixel (io->GetComponentType (), io->GetNumberOfComponents ());
  for (unsigned axis = 0; axis < dims; ++axis)
    {
      size[axis] = io->GetDimensions (axis);
      spacing[axis] = io->GetSpacing (axis);
      origin[axis] = io->GetOrigin (axis);
    }
  for (unsigned column = 0; column < dims; ++column)
    {
      const std::vector<double> cosine = io->GetDirection (column);
      for (unsigned row = 0; row < dims && row < cosine.size (); ++row)
        {
          direction[row * dims + column] = cosine[row];
        }
    }
}

} // namespace

extern "C" int
itklib_factory_reader_new (itklib_pixel_id pixel, unsigned dimension,
                           itklib_object ** out, itklib_error * error)
{
  return itklib_guard (error, [&] {
    if (out == nullptr)
      {
        throw itklib_status{ITKLIB_E_NULL, "output pointer is null",
                            "itklib_factory_reader_new"};
      }
    *out = nullptr;
    register_image_io ();
    itklib_require_built (pixel, dimension);
    itklib_visit_builtin (pixel, dimension, [&] (auto pixel_tag, auto dim_tag) {
      using Pixel = typename decltype (pixel_tag)::type;
      constexpr unsigned Dimension = decltype (dim_tag)::value;
      auto reader = itk::ImageFileReader<Image_Type<Pixel, Dimension>>::New ();
      *out = itklib_adopt (reader.GetPointer (), Itklib_Pixel<Pixel>::Id, Dimension,
                           ITKLIB_CLASS_READER, true);
    });
  });
}

extern "C" int
itklib_factory_writer_new (itklib_pixel_id pixel, unsigned dimension,
                           itklib_object ** out, itklib_error * error)
{
  return itklib_guard (error, [&] {
    if (out == nullptr)
      {
        throw itklib_status{ITKLIB_E_NULL, "output pointer is null",
                            "itklib_factory_writer_new"};
      }
    *out = nullptr;
    register_image_io ();
    itklib_require_built (pixel, dimension);
    itklib_visit_builtin (pixel, dimension, [&] (auto pixel_tag, auto dim_tag) {
      using Pixel = typename decltype (pixel_tag)::type;
      constexpr unsigned Dimension = decltype (dim_tag)::value;
      factory_writer_new<Pixel, Dimension> (out);
    });
  });
}

extern "C" int
itklib_dicom_series_new (itklib_pixel_id pixel, itklib_object ** out,
                         itklib_error * error)
{
  return itklib_guard (error, [&] {
    if (out == nullptr)
      {
        throw itklib_status{ITKLIB_E_NULL, "output pointer is null",
                            "itklib_dicom_series_new"};
      }
    *out = nullptr;
    itklib_require_built (pixel, 3);
    itklib_visit_builtin (pixel, 3, [&] (auto pixel_tag, auto) {
      using Pixel = typename decltype (pixel_tag)::type;
      dicom_new<Pixel> (out);
    });
  });
}

extern "C" int
itklib_dicom_series_set_directory (itklib_object * reader, const char * path,
                                   itklib_error * error)
{
  return itklib_guard (error, [&] {
    if (path == nullptr || path[0] == '\0')
      {
        throw itklib_status{ITKLIB_E_ARG, "DICOM directory is empty",
                            "itklib_dicom_series_set_directory"};
      }
    if (reader == nullptr || reader->obj == nullptr)
      {
        throw itklib_status{ITKLIB_E_NULL, "null series reader",
                            "itklib_dicom_series_set_directory"};
      }
    itklib_visit_builtin (reader->pixel, 3, [&] (auto pixel_tag, auto) {
      using Pixel = typename decltype (pixel_tag)::type;
      dicom_set_directory<Pixel> (reader, path);
    });
  });
}

extern "C" int
itklib_slice_new (itklib_pixel_id pixel, itklib_object ** out, itklib_error * error)
{
  return itklib_guard (error, [&] {
    if (out == nullptr)
      {
        throw itklib_status{ITKLIB_E_NULL, "output pointer is null", "itklib_slice_new"};
      }
    *out = nullptr;
    itklib_require_built (pixel, 3);
    itklib_visit_builtin (pixel, 3, [&] (auto pixel_tag, auto) {
      using Pixel = typename decltype (pixel_tag)::type;
      slice_new<Pixel> (out);
    });
  });
}

extern "C" int
itklib_slice_set (itklib_object * filter, unsigned axis, int64_t index,
                  itklib_error * error)
{
  return itklib_guard (error, [&] {
    if (filter == nullptr || filter->obj == nullptr)
      {
        throw itklib_status{ITKLIB_E_NULL, "null slice filter", "itklib_slice_set"};
      }
    itklib_visit_builtin (filter->pixel, 3, [&] (auto pixel_tag, auto) {
      using Pixel = typename decltype (pixel_tag)::type;
      slice_set<Pixel> (filter, axis, index);
    });
  });
}

extern "C" int
itklib_probe_image (const char * path, unsigned * dimension, uint64_t * size,
                    double * spacing, double * origin, double * direction,
                    int * pixel_id, int * components, itklib_error * error)
{
  return itklib_guard (error, [&] {
    if (path == nullptr || dimension == nullptr || size == nullptr || spacing == nullptr
        || origin == nullptr || direction == nullptr || pixel_id == nullptr
        || components == nullptr)
      {
        throw itklib_status{ITKLIB_E_NULL, "null probe argument", "itklib_probe_image"};
      }
    register_image_io ();
    auto io = itk::ImageIOFactory::CreateImageIO (path, itk::ImageIOFactory::IOFileModeEnum::ReadMode);
    if (io.IsNull ())
      {
        throw itklib_status{ITKLIB_E_ITK, "no ImageIO can read this file",
                            "itklib_probe_image"};
      }
    io->SetFileName (path);
    io->ReadImageInformation ();
    fill_probe (io.GetPointer (), dimension, size, spacing, origin, direction, pixel_id,
                components);
  });
}

extern "C" int
itklib_probe_dicom_series (const char * directory, unsigned * dimension, uint64_t * size,
                           double * spacing, double * origin, double * direction,
                           int * pixel_id, int * components, unsigned * slices,
                           itklib_error * error)
{
  return itklib_guard (error, [&] {
    if (directory == nullptr || dimension == nullptr || size == nullptr || spacing == nullptr
        || origin == nullptr || direction == nullptr || pixel_id == nullptr
        || components == nullptr || slices == nullptr)
      {
        throw itklib_status{ITKLIB_E_NULL, "null DICOM probe argument",
                            "itklib_probe_dicom_series"};
      }
    const auto files = series_files (directory);
    *slices = static_cast<unsigned> (files.size ());
    auto io = itk::GDCMImageIO::New ();
    io->SetFileName (files.front ());
    io->ReadImageInformation ();
    *components = static_cast<int> (io->GetNumberOfComponents ());
    *pixel_id = component_to_pixel (io->GetComponentType (), io->GetNumberOfComponents ());
    using Reader = itk::ImageSeriesReader<itk::Image<float, 3>>;
    auto reader = Reader::New ();
    reader->SetImageIO (io);
    reader->SetFileNames (files);
    reader->UpdateOutputInformation ();
    copy_geometry (reader->GetOutput (), dimension, size, spacing, origin, direction);
  });
}
