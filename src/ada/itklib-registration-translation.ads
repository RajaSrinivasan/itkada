with Itklib.Images;

generic
   with package Img is new Itklib.Images (<>);
package Itklib.Registration.Translation with SPARK_Mode => Off is
   --  Align a moving 2D UInt16 image to a fixed one. The offset is the
   --  translation, in the image's physical units, that maps a fixed-image
   --  point onto the moving image. Identity is the initial guess. The metric
   --  is mean squares and the optimizer is regular-step gradient descent.

   type Offset is record
      X : Long_Float := 0.0;
      Y : Long_Float := 0.0;
   end record;

   function Align (Fixed, Moving : Img.Image) return Offset;
end Itklib.Registration.Translation;
