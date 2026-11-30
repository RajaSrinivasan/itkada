with Interfaces.C;
with Itklib.Thin.Registration;

package body Itklib.Registration.Translation with SPARK_Mode => Off is

   function Align (Fixed, Moving : Img.Image) return Offset is
      X, Y : Interfaces.C.double;
   begin
      Itklib.Thin.Registration.Translation_2D (Fixed.Raw_Handle, Moving.Raw_Handle, X, Y);
      return (X => Long_Float (X), Y => Long_Float (Y));
   end Align;

begin
   if Img.Image_Dimension /= 2 or else Img.Pixel_Kind_Id /= Itklib.UInt16 then
      raise Unsupported_Instantiation
        with "Translation aligns 2D UInt16 images";
   end if;
end Itklib.Registration.Translation;
