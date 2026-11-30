#include "itklib_internal.hpp"

#include "itkCastImageFilter.h"
#include "itkImage.h"
#include "itkImageRegistrationMethodv4.h"
#include "itkMeanSquaresImageToImageMetricv4.h"
#include "itkRegularStepGradientDescentOptimizerv4.h"
#include "itkTranslationTransform.h"

#include <cstdint>

namespace {

using U16_Image = itk::Image<std::uint16_t, 2>;
using Float_Image = itk::Image<float, 2>;
using Transform_Type = itk::TranslationTransform<double, 2>;
using Optimizer_Type = itk::RegularStepGradientDescentOptimizerv4<double>;
using Metric_Type = itk::MeanSquaresImageToImageMetricv4<Float_Image, Float_Image>;
using Registration_Type =
  itk::ImageRegistrationMethodv4<Float_Image, Float_Image, Transform_Type>;

U16_Image *
as_u16_plane (itklib_object * image, const char * where)
{
  if (image == nullptr || image->obj == nullptr)
    {
      throw itklib_status{ITKLIB_E_NULL, "null image", where};
    }
  auto * concrete = dynamic_cast<U16_Image *> (image->obj);
  if (concrete == nullptr || image->klass != ITKLIB_CLASS_IMAGE
      || image->pixel != ITKLIB_UINT16 || image->dim != 2)
    {
      throw itklib_status{ITKLIB_E_ARG,
                          "translation registration needs a 2D UInt16 image", where};
    }
  return concrete;
}

Float_Image::Pointer
as_float (U16_Image * image)
{
  using Cast = itk::CastImageFilter<U16_Image, Float_Image>;
  auto cast = Cast::New ();
  cast->SetInput (image);
  cast->Update ();
  Float_Image::Pointer out = cast->GetOutput ();
  out->DisconnectPipeline ();
  return out;
}

} // namespace

extern "C" int
itklib_translation_register_2d (itklib_object * fixed_image, itklib_object * moving_image,
                                double * offset_x, double * offset_y, itklib_error * error)
{
  return itklib_guard (error, [&] {
    if (offset_x == nullptr || offset_y == nullptr)
      {
        throw itklib_status{ITKLIB_E_NULL, "null offset pointer",
                            "itklib_translation_register_2d"};
      }
    auto fixed = as_float (as_u16_plane (fixed_image, "itklib_translation_register_2d"));
    auto moving = as_float (as_u16_plane (moving_image, "itklib_translation_register_2d"));

    auto metric = Metric_Type::New ();
    auto optimizer = Optimizer_Type::New ();
    auto registration = Registration_Type::New ();
    auto initial = Transform_Type::New ();
    Transform_Type::ParametersType initial_parameters (initial->GetNumberOfParameters ());
    initial_parameters.Fill (0.0);
    initial->SetParameters (initial_parameters);

    optimizer->SetDoEstimateLearningRateOnce (false);
    optimizer->SetDoEstimateLearningRateAtEachIteration (false);
    optimizer->SetLearningRate (2.0);
    optimizer->SetMinimumStepLength (0.001);
    optimizer->SetRelaxationFactor (0.5);
    optimizer->SetNumberOfIterations (300);

    registration->SetMetric (metric);
    registration->SetOptimizer (optimizer);
    registration->SetInitialTransform (initial);
    registration->SetInPlace (true);
    registration->SetNumberOfLevels (1);
    registration->SetMetricSamplingStrategy (Registration_Type::NONE);
    registration->SetFixedImage (fixed);
    registration->SetMovingImage (moving);
    registration->Update ();

    const auto parameters = initial->GetParameters ();
    if (parameters.GetSize () != 2)
      {
        throw itklib_status{ITKLIB_E_ITK, "translation did not return two parameters",
                            "itklib_translation_register_2d"};
      }
    *offset_x = parameters[0];
    *offset_y = parameters[1];
  });
}
