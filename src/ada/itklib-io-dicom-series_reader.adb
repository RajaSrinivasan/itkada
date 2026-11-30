with Itklib.Supported;
with Itklib.Thin;
with Itklib.Thin.Formats;

package body Itklib.IO.DICOM.Series_Reader with SPARK_Mode => Off is

   function Create return Filter is
   begin
      return Result : Filter do
         Result.Set_Raw_Handle (Itklib.Thin.Formats.Dicom_Series_New (Img.Pixel_Kind_Id));
      end return;
   end Create;

   procedure Set_Directory (F : in out Filter; Path : String) is
   begin
      Itklib.Thin.Formats.Dicom_Series_Set_Directory (F.Raw_Handle, Path);
   end Set_Directory;

   function Get_Output (F : Filter) return Img.Image is
   begin
      return Img.From_Handle (Thin.Get_Output (F.Raw_Handle));
   end Get_Output;

begin
   if Img.Image_Dimension /= 3
     or else not Itklib.Supported.Image_Built (Img.Pixel_Kind_Id, 3)
   then
      raise Unsupported_Instantiation
        with "DICOM series reader is built for 3D images of a built pixel type";
   end if;
end Itklib.IO.DICOM.Series_Reader;
