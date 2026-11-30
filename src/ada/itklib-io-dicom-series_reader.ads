with Itklib.Images;
with Itklib.Process_Object;

generic
   with package Img is new Itklib.Images (<>);
package Itklib.IO.DICOM.Series_Reader with SPARK_Mode => Off is
   --  itk::ImageSeriesReader plus GDCMSeriesFileNames. Set_Directory
   --  selects the first series in that folder and sorts the slices.

   type Filter is limited new Itklib.Process_Object.Object with private;

   function Create return Filter;
   procedure Set_Directory (F : in out Filter; Path : String);
   function Get_Output (F : Filter) return Img.Image;

private
   type Filter is limited new Itklib.Process_Object.Object with null record;
end Itklib.IO.DICOM.Series_Reader;
